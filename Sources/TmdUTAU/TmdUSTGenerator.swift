import Foundation
import TmdMIDI
import TmdSwift

/// Options for configuring UTAU `.ust` exports.
public struct USTExportOptions: Sendable, Equatable {
    /// Title of the project. If empty, falls back to the sheet's name.
    public var projectName: String
    /// Voice directory path to embed in UST settings.
    public var voiceDir: String
    /// Default lyric to use if none is provided for a note.
    public var defaultLyric: String
    /// Optional sequence of lyrics to apply to consecutive notes.
    public var lyrics: [String]
    /// Ticks per quarter note (standard UTAU PPQ is 480).
    public var ticksPerQuarter: UInt16

    public init(
        projectName: String = "",
        voiceDir: String = "",
        defaultLyric: String = "a",
        lyrics: [String] = [],
        ticksPerQuarter: UInt16 = 480
    ) {
        self.projectName = projectName
        self.voiceDir = voiceDir
        self.defaultLyric = defaultLyric
        self.lyrics = lyrics
        self.ticksPerQuarter = ticksPerQuarter
    }
}

/// Exporter for UTAU sequence text (`.ust`) format, fully compatible with
/// original UTAU and modern cross-platform OpenUtau.
public struct TmdUSTGenerator: Sendable {
    /// Generates a `.ust` formatted string from a parsed TMD `Sheet`.
    ///
    /// - Parameters:
    ///   - sheet: The parsed TMD score sheet.
    ///   - targetInstrument: Specific instrument track to export. If nil, auto-selects vocal tracks.
    ///   - options: Configuration options including project name and lyrics.
    /// - Returns: A complete UTAU Sequence Text (`.ust`) string.
    public static func generateUST(
        from sheet: Sheet,
        targetInstrument: String? = nil,
        options: USTExportOptions = USTExportOptions()
    ) -> String {
        let selectedInstrument = resolveTargetInstrument(sheet: sheet, requested: targetInstrument)
        let timeline = TmdPlaybackRenderer.render(sheet: sheet, instrument: selectedInstrument)

        let initialTempo = sheet.speed > 0 ? sheet.speed : 120.0
        let title =
            options.projectName.isEmpty
            ? (sheet.name.isEmpty ? "TMD UTAU Score" : sheet.name) : options.projectName

        var lines: [String] = [
            "[#SETTING]",
            String(format: "Tempo=%.2f", initialTempo),
            "Tracks=1",
            "ProjectName=\(title)",
            "VoiceDir=\(options.voiceDir)",
            "OutFile=",
            "CacheDir=",
            "Tool1=",
            "Tool2=",
            "Mode2=True",
            "Charset=UTF-8",
            "",
        ]

        var currentTick = 0
        var currentTempo = initialTempo
        var noteIndex = 0
        var lyricIndex = 0
        let ticksPerQuarter = Double(options.ticksPerQuarter)
        func tick(at position: Double) -> Int {
            Int((position * ticksPerQuarter).rounded())
        }

        // A pickup can sound over a rest from another occurrence. Serialize only
        // the gaps between notes so overlapping rests never add time to the UST.
        let notes = timeline.monophonicEvents(mergeMelisma: true).filter { $0.content.isNote }
        for (index, event) in notes.enumerated() {
            guard case .note(let note) = event.content else { continue }
            let start = max(currentTick, tick(at: event.position))
            var end = tick(at: event.position + event.duration)
            // UST is monophonic. Preserve the next onset when notes overlap,
            // subject to the minimum length of one tick per note.
            if index + 1 < notes.count {
                end = min(end, tick(at: notes[index + 1].position))
            }
            end = max(start + 1, end)

            if start > currentTick {
                lines.append(contentsOf: formatRestNote(index: noteIndex, ticks: start - currentTick))
                noteIndex += 1
            }

            let pitch = TmdMIDIGenerator.noteToMIDIPitch(note, keyOffset: event.state.keyOffset)
            let lyric: String
            if let clean = event.lyric?.cleanWord, !clean.isEmpty {
                lyric = clean
            } else if event.isLyricMelisma {
                lyric = "-"
            } else if lyricIndex < options.lyrics.count {
                lyric = options.lyrics[lyricIndex]
                lyricIndex += 1
            } else {
                lyric = options.defaultLyric
            }

            var noteLines: [String] = [
                String(format: "[#%04d]", noteIndex),
                "Length=\(end - start)",
                "Lyric=\(lyric)",
                "NoteNum=\(pitch)",
                "PreUtterance=",
                "Intensity=100",
                "Modulation=0",
            ]

            if abs(event.state.tempo - currentTempo) > 0.001 {
                noteLines.append(String(format: "Tempo=%.2f", event.state.tempo))
                currentTempo = event.state.tempo
            }

            noteLines.append("")
            lines.append(contentsOf: noteLines)
            noteIndex += 1
            currentTick = end
        }

        let silenceEnd = timeline.events.reduce(0.0) { end, event in
            switch event.content {
            case .rest:
                return max(end, event.position + event.duration)
            case .chord, .percussion:
                // These events are not sung, but their onsets can follow the last note.
                return max(end, event.position)
            case .note:
                return end
            }
        }
        let trailingTicks = tick(at: silenceEnd) - currentTick
        if trailingTicks > 0 {
            lines.append(contentsOf: formatRestNote(index: noteIndex, ticks: trailingTicks))
        }

        lines.append("[#TRACKEND]")
        lines.append("")
        return lines.joined(separator: "\r\n")
    }

    private static func formatRestNote(index: Int, ticks: Int) -> [String] {
        [
            String(format: "[#%04d]", index),
            "Length=\(ticks)",
            "Lyric=R",
            "NoteNum=60",
            "PreUtterance=",
            "",
        ]
    }

    public static func resolveTargetInstrument(sheet: Sheet, requested: String?) -> String {
        sheet.resolveVocalInstrument(requested: requested)
    }
}
