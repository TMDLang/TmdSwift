import Foundation

/// A format-independent musical item produced from a TMD score.
public enum PlaybackContent: Equatable, Sendable {
    case note(Note)
    case chord(ChordSymbol)
    case rest
    case percussion(String)

    /// Whether this event produces audible sound (as opposed to `.rest`).
    public var isSounding: Bool {
        switch self {
        case .note, .chord, .percussion: true
        case .rest: false
        }
    }

    /// Whether this event is a single pitched `.note`.
    public var isNote: Bool {
        switch self {
        case .note: true
        default: false
        }
    }
}

/// The playback state effective at a point on the timeline.
public struct PlaybackState: Equatable, Sendable {
    public let tempo: Double
    public let keyOffset: Int
    public let declaredKey: String?
    public let timeSignature: Beat
    public let dynamicLevel: DynamicMark

    public init(
        tempo: Double,
        keyOffset: Int,
        declaredKey: String? = nil,
        timeSignature: Beat,
        dynamicLevel: DynamicMark = .mf
    )
    {
        self.tempo = tempo
        self.keyOffset = keyOffset
        self.declaredKey = declaredKey
        self.timeSignature = timeSignature
        self.dynamicLevel = dynamicLevel
    }
}

/// A musical event expressed in quarter-note units.
public struct PlaybackEvent: Equatable, Sendable {
    public let position: Double
    public let duration: Double
    public let content: PlaybackContent
    public let state: PlaybackState
    public let lyric: LyricSyllable?
    public let isLyricMelisma: Bool
    public let stanzaLyrics: [Int: LyricSoundingUnit]

    public init(
        position: Double,
        duration: Double,
        content: PlaybackContent,
        state: PlaybackState,
        lyric: LyricSyllable? = nil,
        isLyricMelisma: Bool = false,
        stanzaLyrics: [Int: LyricSoundingUnit] = [:]
    ) {
        self.position = position
        self.duration = duration
        self.content = content
        self.state = state
        self.lyric = lyric
        self.isLyricMelisma = isLyricMelisma
        self.stanzaLyrics = stanzaLyrics
    }
}

/// A directive applied at an absolute position on the playback timeline.
public struct PlaybackDirectiveEvent: Equatable, Sendable {
    public let position: Double
    public let kind: SectionDirectiveKind
    public let state: PlaybackState
}

/// One assignment's ordered playback material.
public struct PlaybackTrack: Equatable, Sendable {
    public let assignment: String
    public let events: [PlaybackEvent]
    public let directives: [PlaybackDirectiveEvent]
    public let duration: Double
}

/// The common timeline consumed by format-specific exporters.
public struct PlaybackTimeline: Equatable, Sendable {
    public let events: [PlaybackEvent]
    public let directives: [PlaybackDirectiveEvent]
    public let duration: Double
    public let assignment: String?

    public var track: PlaybackTrack? {
        guard let assignment else { return nil }
        return PlaybackTrack(
            assignment: assignment, events: events, directives: directives, duration: duration)
    }

    public init(
        events: [PlaybackEvent], directives: [PlaybackDirectiveEvent], duration: Double,
        assignment: String? = nil
    ) {
        self.events = events
        self.directives = directives
        self.duration = duration
        self.assignment = assignment
    }

    /// Returns timeline events with simultaneous `.note` events collapsed to the highest-pitched note,
    /// suitable for monophonic singing-synthesizer exporters (VSQ, VSQX, UST).
    /// When `mergeMelisma` is true, notes marked with `isLyricMelisma` (`-` lyric token) extend the previous note's duration.
    public func monophonicEvents(mergeMelisma: Bool = false) -> [PlaybackEvent] {
        var result: [PlaybackEvent] = []
        var i = 0
        while i < events.count {
            let ev = events[i]
            if case .note(let note) = ev.content {
                var bestEvent = ev
                var bestPitch = note.midiPitch(keyOffset: ev.state.keyOffset)
                var j = i + 1
                while j < events.count && abs(events[j].position - ev.position) < 1e-4 {
                    let nextEv = events[j]
                    if case .note(let nextNote) = nextEv.content {
                        let p = nextNote.midiPitch(keyOffset: nextEv.state.keyOffset)
                        if p > bestPitch {
                            bestPitch = p
                            bestEvent = nextEv
                        }
                    }
                    j += 1
                }
                if mergeMelisma && bestEvent.isLyricMelisma,
                    let prev = result.last,
                    prev.content == bestEvent.content,
                    prev.state == bestEvent.state,
                    abs((prev.position + prev.duration) - bestEvent.position) < 1e-4
                {
                    let extendedDur = max(
                        prev.duration,
                        (bestEvent.position + bestEvent.duration) - prev.position
                    )
                    result[result.count - 1] = PlaybackEvent(
                        position: prev.position,
                        duration: extendedDur,
                        content: prev.content,
                        state: prev.state,
                        lyric: prev.lyric,
                        isLyricMelisma: prev.isLyricMelisma,
                        stanzaLyrics: prev.stanzaLyrics
                    )
                } else {
                    result.append(bestEvent)
                }
                i = j
            } else {
                result.append(ev)
                i += 1
            }
        }
        return result
    }
}

/// A semantic playback issue found before target-specific rendering.
public struct PlaybackValidationIssue: Equatable, Sendable, CustomStringConvertible {
    public let sectionName: String
    public let assignment: String
    public let firstOffset: Int
    public let secondOffset: Int

    public var description: String {
        "Overlapping entries for assignment \(assignment) in section \(sectionName) at offsets \(firstOffset) and \(secondOffset)"
    }
}

public struct PlaybackTempoConflict: Equatable, Sendable {
    public let position: Double
    public let tempos: [Double]
}

/// A contiguous segment of uniform tempo and time signature on the playback timeline.
public struct TempoSegment: Equatable, Sendable {
    public var quarterStart: Double
    public var secondStart: Double
    public var bpm: Double
    public var timeSignature: Beat

    public init(quarterStart: Double, secondStart: Double, bpm: Double, timeSignature: Beat) {
        self.quarterStart = quarterStart
        self.secondStart = secondStart
        self.bpm = bpm
        self.timeSignature = timeSignature
    }
}

/// Expands immutable TMD AST data into a shared playback timeline.
public enum TmdPlaybackRenderer {
    public static let defaultTempoBPM: Double = 120.0
    public static let minTempoBPM: Double = 10.0
    public static let maxTempoBPM: Double = 1000.0

    /// Clamps a tempo in BPM to the supported range `[10.0, 1000.0]`.
    public static func clampTempo(_ bpm: Double) -> Double {
        guard bpm.isFinite else { return defaultTempoBPM }
        return min(maxTempoBPM, max(minTempoBPM, bpm))
    }

    private struct PlaybackOrderCursor {
        var state: PlaybackState
        var timelinePosition = 0.0

        init(sheet: Sheet) {
            state = initialState(for: sheet)
        }

        mutating func visit(_ order: Playback) -> (name: String, stanza: Int?)? {
            switch order {
            case .relative(let value):
                if let delta = Int(value.replacingOccurrences(of: "+", with: "")) {
                    state = PlaybackState(
                        tempo: state.tempo, keyOffset: state.keyOffset + delta,
                        declaredKey: state.declaredKey,
                        timeSignature: state.timeSignature, dynamicLevel: state.dynamicLevel)
                }
                return nil
            case .absolute(let value):
                state = PlaybackState(
                    tempo: state.tempo, keyOffset: KeySignature(string: value).semitoneOffset,
                    declaredKey: state.declaredKey,
                    timeSignature: state.timeSignature, dynamicLevel: state.dynamicLevel)
                return nil
            case .name(let rawName):
                return Playback.parseSectionSelector(rawName)
            case .macro:
                return nil
            }
        }

        mutating func advance(by duration: Double) {
            timelinePosition += duration
        }
    }

    private static func orders(for sheet: Sheet) -> [Playback] {
        sheet.effectivePlaybackOrders
    }

    /// Builds piece-wise linear tempo segments from conductor directives.
    public static func buildTempoSegments(
        initialTempo: Double,
        initialBeat: Beat = Beat(),
        directives: [PlaybackDirectiveEvent]
    ) -> [TempoSegment] {
        let startBpm = initialTempo > 0 ? clampTempo(initialTempo) : defaultTempoBPM
        var segments: [TempoSegment] = [
            TempoSegment(
                quarterStart: 0,
                secondStart: 0,
                bpm: startBpm,
                timeSignature: initialBeat
            )
        ]
        let sortedDirectives = directives.sorted { $0.position < $1.position }
        for directive in sortedDirectives {
            let affectsTempoOrMeter: Bool =
                switch directive.kind {
                case .tempo, .relativeTempo, .timeSignature: true
                case .dynamics, .absoluteKey, .explicitKey, .relativeKey, .fixedPitch, .breathMark:
                    false
                }
            guard affectsTempoOrMeter else { continue }
            let last = segments[segments.count - 1]
            let clampedBpm = clampTempo(directive.state.tempo)
            if directive.position > last.quarterStart {
                let deltaQuarters = directive.position - last.quarterStart
                let deltaSeconds = deltaQuarters * (60.0 / last.bpm)
                let secondStart = last.secondStart + deltaSeconds
                segments.append(
                    TempoSegment(
                        quarterStart: directive.position,
                        secondStart: secondStart,
                        bpm: clampedBpm,
                        timeSignature: directive.state.timeSignature
                    )
                )
            } else if directive.position == last.quarterStart {
                segments[segments.count - 1].bpm = clampedBpm
                segments[segments.count - 1].timeSignature = directive.state.timeSignature
            }
        }
        return segments
    }

    /// Converts a quarter-note position into elapsed seconds using piece-wise tempo segments.
    public static func quarterToSeconds(_ quarter: Double, segments: [TempoSegment]) -> Double {
        if quarter <= 0 || segments.isEmpty { return 0 }
        var seg = segments[0]
        for s in segments.reversed() where quarter >= s.quarterStart {
            seg = s
            break
        }
        let deltaQuarters = quarter - seg.quarterStart
        return seg.secondStart + deltaQuarters * (60.0 / seg.bpm)
    }

    private static func initialState(for sheet: Sheet) -> PlaybackState {
        PlaybackState(
            tempo: sheet.speed > 0 ? clampTempo(sheet.speed) : defaultTempoBPM,
            keyOffset: sheet.keySignature.semitoneOffset,
            declaredKey: sheet.declaredKey,
            timeSignature: sheet.beat
        )
    }

    /// Finds different absolute tempo values declared at the same playback position.
    public static func validateTempoConflicts(sheet: Sheet) -> [PlaybackTempoConflict] {
        var directives: [PlaybackDirectiveEvent] = []
        for assignment in sheet.distinctAssignments() {
            directives.append(contentsOf: render(sheet: sheet, instrument: assignment).directives)
        }
        let grouped = Dictionary(grouping: directives) { $0.position }
        return grouped.compactMap { position, values in
            let tempos = Array(
                Set(
                    values.compactMap { directive -> Double? in
                        if case .tempo(let value) = directive.kind { return value }
                        return nil
                    })
            ).sorted()
            guard tempos.count > 1 else { return nil }
            return PlaybackTempoConflict(position: position, tempos: tempos)
        }.sorted { $0.position < $1.position }
    }

    /// Validates source entries that will be assembled into the same assignment track.
    /// Entries may be adjacent; only their occupied measure ranges may not overlap.
    public static func validate(sheet: Sheet) -> [PlaybackValidationIssue] {
        let grouped = Dictionary(grouping: sheet.entries.filter { !$0.isPrototype }) {
            "\($0.name.lowercased())\u{0}\($0.assignment!.lowercased())"
        }
        var issues: [PlaybackValidationIssue] = []
        for entries in grouped.values {
            for index in entries.indices {
                for otherIndex in entries.index(after: index)..<entries.endIndex {
                    let first = entries[index]
                    let second = entries[otherIndex]
                    let firstRange = range(of: first, in: sheet, beat: sheet.beat)
                    let secondRange = range(of: second, in: sheet, beat: sheet.beat)
                    if max(firstRange.lowerBound, secondRange.lowerBound)
                        < min(firstRange.upperBound, secondRange.upperBound)
                    {
                        issues.append(
                            PlaybackValidationIssue(
                                sectionName: first.name,
                                assignment: first.assignment ?? "",
                                firstOffset: first.start,
                                secondOffset: second.start
                            ))
                    }
                }
            }
        }
        return issues
    }

    /// Resolves the initial time signature for an entry, checking the entry's own leading
    /// `.timeSignature` directive at position 0 first, then any sibling entry in the same section,
    /// and finally falling back to `fallback`.
    public static func entryInitialBeat(
        for entry: Entry, in sheet: Sheet? = nil, fallback: Beat
    ) -> Beat {
        if let firstSec = entry.sections.first {
            for dir in firstSec.directives where dir.position == 0 {
                if case .timeSignature(let b) = dir.kind {
                    return b
                }
            }
        }
        if let sheet {
            for sibling in sheet.entries where sibling.name == entry.name {
                if let firstSec = sibling.sections.first {
                    for dir in firstSec.directives where dir.position == 0 {
                        if case .timeSignature(let b) = dir.kind {
                            return b
                        }
                    }
                }
            }
        }
        return fallback
    }

    private static func range(of entry: Entry, in sheet: Sheet? = nil, beat: Beat) -> Range<Double>
    {
        let duration = entry.sections.reduce(0.0) { total, section in
            let unitDuration = 4.0 / Double(max(1, section.noteLength))
            return total
                + section.unitGroups.reduce(0.0) { $0 + Double(max(0, $1.length)) * unitDuration }
        }
        let effectiveBeat = entryInitialBeat(for: entry, in: sheet, fallback: beat)
        let start = Double(entry.start) * measureDuration(for: effectiveBeat)
        return start..<start + duration
    }

    /// Renders one instrument's playback sequence in quarter-note units.
    public static func render(sheet inputSheet: Sheet, instrument: String) -> PlaybackTimeline {
        let sheet = TmdMacroEvaluator.expandOrTrap(inputSheet)
        let paragraphs = sheet.entries.filter {
            $0.assignment?.caseInsensitiveCompare(instrument) == .orderedSame
        }
        let orders = orders(for: sheet)
        var cursor = PlaybackOrderCursor(sheet: sheet)
        var events: [PlaybackEvent] = []
        var directives: [PlaybackDirectiveEvent] = []

        for order in orders {
            guard let target = cursor.visit(order) else { continue }
            let name = target.name
            let requestedStanza = target.stanza
            let matchingParagraphs = paragraphs.filter { $0.name == name }
            let paragraphDuration = duration(of: name, in: sheet, beat: cursor.state.timeSignature)
            guard !matchingParagraphs.isEmpty else {
                cursor.advance(by: paragraphDuration)
                continue
            }

            for paragraph in matchingParagraphs {
                let entryBeat = entryInitialBeat(
                    for: paragraph, in: sheet, fallback: cursor.state.timeSignature)
                let start =
                    cursor.timelinePosition + Double(paragraph.start)
                    * measureDuration(for: entryBeat)
                let minTimeSigPos =
                    (paragraph.start < 0 && cursor.timelinePosition > 0)
                    ? cursor.timelinePosition : start
                let paragraphState =
                    paragraph.pitchMode == .fixed
                    ? PlaybackState(
                        tempo: cursor.state.tempo, keyOffset: 0,
                        declaredKey: cursor.state.declaredKey,
                        timeSignature: cursor.state.timeSignature,
                        dynamicLevel: cursor.state.dynamicLevel)
                    : cursor.state
                let rendered = render(
                    paragraph: paragraph,
                    start: start,
                    state: paragraphState,
                    fixedPitch: paragraph.pitchMode == .fixed,
                    minTimeSignaturePosition: minTimeSigPos,
                    requestedStanza: requestedStanza
                )
                events.append(contentsOf: rendered.events)
                directives.append(contentsOf: rendered.directives)
                cursor.state = PlaybackState(
                    tempo: rendered.state.tempo,
                    keyOffset: paragraph.pitchMode == .fixed
                        ? cursor.state.keyOffset : rendered.state.keyOffset,
                    declaredKey: rendered.state.declaredKey,
                    timeSignature: cursor.state.timeSignature,
                    dynamicLevel: rendered.state.dynamicLevel
                )
            }
            cursor.advance(by: paragraphDuration)
        }

        // Shift the entire timeline forward so that the earliest event across all instruments in the score
        // starts at exactly position 0.0, preserving inter-instrument entrance relationships.
        let globalMin = globalEarliestPosition(in: sheet)
        let minEventPosition = events.map(\.position).min() ?? 0.0
        let minDirectivePosition = directives.map(\.position).min() ?? 0.0
        let localMin = min(minEventPosition, minDirectivePosition)
        let earliestPosition = min(globalMin, localMin)
        let offset = earliestPosition < 0.0 ? -earliestPosition : 0.0

        let adjustedEvents = events.map { event in
            PlaybackEvent(
                position: event.position + offset,
                duration: event.duration,
                content: event.content,
                state: event.state,
                lyric: event.lyric,
                isLyricMelisma: event.isLyricMelisma,
                stanzaLyrics: event.stanzaLyrics
            )
        }
        let adjustedDirectives = directives.map { directive in
            PlaybackDirectiveEvent(
                position: directive.position + offset,
                kind: directive.kind,
                state: directive.state
            )
        }

        return PlaybackTimeline(
            events: adjustedEvents.sorted { $0.position < $1.position },
            directives: sortedAndDeduplicatedDirectives(adjustedDirectives),
            duration: cursor.timelinePosition + offset,
            assignment: paragraphs.first?.assignment ?? instrument
        )
    }

    /// Renders the score-level conductor timeline by merging directives in chronological playback order.
    public static func renderConductor(sheet inputSheet: Sheet) -> PlaybackTimeline {
        let sheet = TmdMacroEvaluator.expandOrTrap(inputSheet)
        let instruments = sheet.distinctInstruments(fallbackToDefault: false)
        let sourceTimelines = instruments.map { render(sheet: sheet, instrument: $0) }
        let globalMin = globalEarliestPosition(in: sheet)
        let offset = globalMin < 0.0 ? -globalMin : 0.0

        let orders = orders(for: sheet)
        var cursor = PlaybackOrderCursor(sheet: sheet)
        var orderedDirectives: [PlaybackDirectiveEvent] = []

        for order in orders {
            guard let target = cursor.visit(order) else { continue }
            let name = target.name
            let matchingParagraphs = sheet.entries.filter { $0.name == name && !$0.isPrototype }
            let paragraphDuration = duration(of: name, in: sheet, beat: cursor.state.timeSignature)
            guard !matchingParagraphs.isEmpty else {
                cursor.advance(by: paragraphDuration)
                continue
            }
            var leadingAndInterior: [PlaybackDirectiveEvent] = []
            var trailing: [PlaybackDirectiveEvent] = []
            let sectionEnd = cursor.timelinePosition + paragraphDuration

            for paragraph in matchingParagraphs {
                let entryBeat = entryInitialBeat(
                    for: paragraph, in: sheet, fallback: cursor.state.timeSignature)
                let start =
                    cursor.timelinePosition + Double(paragraph.start)
                    * measureDuration(for: entryBeat)
                let minTimeSigPos =
                    (paragraph.start < 0 && cursor.timelinePosition > 0)
                    ? cursor.timelinePosition : start
                let paragraphState =
                    paragraph.pitchMode == .fixed
                    ? PlaybackState(
                        tempo: cursor.state.tempo, keyOffset: 0,
                        declaredKey: cursor.state.declaredKey,
                        timeSignature: cursor.state.timeSignature,
                        dynamicLevel: cursor.state.dynamicLevel)
                    : cursor.state
                let rendered = render(
                    paragraph: paragraph,
                    start: start,
                    state: paragraphState,
                    fixedPitch: paragraph.pitchMode == .fixed,
                    minTimeSignaturePosition: minTimeSigPos
                )
                for dir in rendered.directives where dir.kind != .breathMark {
                    let shifted = PlaybackDirectiveEvent(
                        position: dir.position + offset,
                        kind: dir.kind,
                        state: dir.state
                    )
                    if dir.position >= sectionEnd - 1e-6 {
                        trailing.append(shifted)
                    } else {
                        leadingAndInterior.append(shifted)
                    }
                }
                cursor.state = PlaybackState(
                    tempo: rendered.state.tempo,
                    keyOffset: paragraph.pitchMode == .fixed
                        ? cursor.state.keyOffset : rendered.state.keyOffset,
                    declaredKey: rendered.state.declaredKey,
                    timeSignature: cursor.state.timeSignature,
                    dynamicLevel: rendered.state.dynamicLevel
                )
            }
            orderedDirectives.append(contentsOf: leadingAndInterior)
            orderedDirectives.append(contentsOf: trailing)
            cursor.advance(by: paragraphDuration)
        }

        var merged: [PlaybackDirectiveEvent] = []
        for directive in orderedDirectives {
            if let existingIdx = merged.firstIndex(where: {
                abs($0.position - directive.position) < 1e-6 && $0.kind == directive.kind
            }) {
                merged.remove(at: existingIdx)
            }
            merged.append(directive)
        }

        var state = initialState(for: sheet)
        let directives = merged.enumerated()
            .sorted {
                abs($0.element.position - $1.element.position) < 1e-6
                    ? $0.offset < $1.offset
                    : $0.element.position < $1.element.position
            }
            .map(\.element)
            .map { directive in
                state = directive.kind.applied(to: state)
                return PlaybackDirectiveEvent(
                    position: directive.position, kind: directive.kind, state: state)
            }

        return PlaybackTimeline(
            events: [],
            directives: directives,
            duration: sourceTimelines.map(\.duration).max() ?? 0
        )
    }

    private struct LyricSlotKey: Hashable {
        let groupIndex: Int
        let unitIndex: Int
    }

    private static func buildLyricSlotMaps(
        for section: Section,
        requestedStanza: Int?
    ) -> (
        activeBySlot: [LyricSlotKey: LyricSoundingUnit],
        stanzasBySlot: [LyricSlotKey: [Int: LyricSoundingUnit]]
    ) {
        guard !section.lyrics.isEmpty else { return ([:], [:]) }
        var byPhrase: [Range<Int>: [LyricLine]] = [:]
        var phraseOrder: [Range<Int>] = []
        for line in section.lyrics {
            if byPhrase[line.unitGroupRange] == nil {
                phraseOrder.append(line.unitGroupRange)
            }
            byPhrase[line.unitGroupRange, default: []].append(line)
        }

        var activeBySlot: [LyricSlotKey: LyricSoundingUnit] = [:]
        var stanzasBySlot: [LyricSlotKey: [Int: LyricSoundingUnit]] = [:]

        for phraseRange in phraseOrder {
            guard let phraseLyrics = byPhrase[phraseRange], !phraseLyrics.isEmpty else { continue }
            let activeLine: LyricLine?
            if let req = requestedStanza {
                activeLine =
                    phraseLyrics.first { $0.stanza == req || (req == 1 && $0.stanza == nil) }
                    ?? (phraseLyrics.count == 1 ? phraseLyrics[0] : nil)
            } else {
                activeLine =
                    phraseLyrics.first { $0.stanza == nil || $0.stanza == 1 }
                    ?? phraseLyrics.first
            }

            let measureRanges =
                activeLine?.measureUnitGroupRanges
                ?? phraseLyrics.first?.measureUnitGroupRanges
                ?? [phraseRange]

            for (mIdx, mRange) in measureRanges.enumerated() {
                let activeMeasureUnits =
                    (activeLine != nil && mIdx < activeLine!.measures.count)
                    ? activeLine!.measures[mIdx].flatSoundingUnits
                    : []
                let stanzaMeasureUnits: [(stanza: Int, units: [LyricSoundingUnit])]
                if requestedStanza != nil {
                    stanzaMeasureUnits =
                        activeMeasureUnits.isEmpty ? [] : [(1, activeMeasureUnits)]
                } else {
                    stanzaMeasureUnits =
                        phraseLyrics.compactMap { line in
                            let idx = line.stanza ?? 1
                            guard (1...64).contains(idx), mIdx < line.measures.count else {
                                return nil
                            }
                            return (idx, line.measures[mIdx].flatSoundingUnits)
                        }
                }

                let lower = max(0, min(section.unitGroups.count, mRange.lowerBound))
                let upper = max(lower, min(section.unitGroups.count, mRange.upperBound))
                var measureCursor = 0
                for gIdx in lower..<upper {
                    let group = section.unitGroups[gIdx]
                    for uIdx in 0..<group.units.count {
                        let key = LyricSlotKey(groupIndex: gIdx, unitIndex: uIdx)
                        if measureCursor < activeMeasureUnits.count {
                            activeBySlot[key] = activeMeasureUnits[measureCursor]
                        } else if group.units[uIdx] == .rest {
                            activeBySlot[key] = .rest
                        }
                        var stanzaDict: [Int: LyricSoundingUnit] = [:]
                        for item in stanzaMeasureUnits {
                            if measureCursor < item.units.count {
                                stanzaDict[item.stanza] = item.units[measureCursor]
                            } else if group.units[uIdx] == .rest {
                                stanzaDict[item.stanza] = .rest
                            }
                        }
                        if !stanzaDict.isEmpty {
                            stanzasBySlot[key] = stanzaDict
                        }
                        measureCursor += 1
                    }
                }
            }
        }
        return (activeBySlot, stanzasBySlot)
    }

    private static func render(
        paragraph: Entry,
        start: Double,
        state initialState: PlaybackState,
        fixedPitch: Bool,
        minTimeSignaturePosition: Double? = nil,
        requestedStanza: Int? = nil
    ) -> (
        events: [PlaybackEvent], directives: [PlaybackDirectiveEvent], state: PlaybackState,
        duration: Double
    ) {
        var state = initialState
        var events: [PlaybackEvent] = []
        var directives: [PlaybackDirectiveEvent] = []
        var position = start
        let effectiveMinTimeSigPos = minTimeSignaturePosition ?? start
        var deferredTimeSignatures: [(position: Double, kind: SectionDirectiveKind)] = []

        for section in paragraph.sections {
            let unitDuration = 4.0 / Double(max(1, section.noteLength))
            let sortedDirectives = section.directives.sorted { $0.position < $1.position }
            var directiveIndex = 0
            var sectionPosition = 0
            let lyricMaps = buildLyricSlotMaps(for: section, requestedStanza: requestedStanza)

            for (groupIndex, group) in section.unitGroups.enumerated() {
                while !deferredTimeSignatures.isEmpty,
                    position >= effectiveMinTimeSigPos - 1e-6
                {
                    let deferred = deferredTimeSignatures.removeFirst()
                    state = deferred.kind.applied(to: state, fixedPitch: fixedPitch)
                    directives.append(
                        PlaybackDirectiveEvent(
                            position: deferred.position,
                            kind: deferred.kind,
                            state: state
                        ))
                }
                while directiveIndex < sortedDirectives.count,
                    sortedDirectives[directiveIndex].position <= sectionPosition
                {
                    let directive = sortedDirectives[directiveIndex]
                    if case .timeSignature = directive.kind,
                        position < effectiveMinTimeSigPos - 1e-6
                    {
                        deferredTimeSignatures.append(
                            (position: effectiveMinTimeSigPos, kind: directive.kind))
                    } else {
                        state = directive.kind.applied(to: state, fixedPitch: fixedPitch)
                        directives.append(
                            PlaybackDirectiveEvent(
                                position: position,
                                kind: directive.kind,
                                state: state
                            ))
                    }
                    directiveIndex += 1
                }

                let groupDuration = Double(max(0, group.length)) * unitDuration
                let activeUnits = group.units.filter { $0 != .tie }

                if !group.breathPositions.isEmpty {
                    let slotDur =
                        group.units.isEmpty ? 0.0 : (groupDuration / Double(group.units.count))
                    for breathIdx in group.breathPositions.sorted() {
                        let breathPos = position + Double(breathIdx) * slotDur
                        directives.append(
                            PlaybackDirectiveEvent(
                                position: breathPos,
                                kind: .breathMark,
                                state: state
                            ))
                    }
                }

                if activeUnits.isEmpty {
                    // All units in group are ties
                    if !events.isEmpty {
                        // Extend the duration of the most recent note(s) or chord
                        // If multiple events occurred at the same position, extend all of them (e.g. multiNote)
                        let lastPos = events.last!.position
                        var i = events.count - 1
                        while i >= 0 && abs(events[i].position - lastPos) < 1e-6 {
                            let ev = events[i]
                            events[i] = PlaybackEvent(
                                position: ev.position,
                                duration: ev.duration + groupDuration,
                                content: ev.content,
                                state: ev.state,
                                lyric: ev.lyric,
                                isLyricMelisma: ev.isLyricMelisma,
                                stanzaLyrics: ev.stanzaLyrics
                            )
                            i -= 1
                        }
                    } else {
                        // Leading tie with no preceding note acts as rest
                        events.append(
                            PlaybackEvent(
                                position: position, duration: groupDuration, content: .rest,
                                state: state))
                    }
                } else {
                    let baseSlotDuration = groupDuration / Double(max(1, group.units.count))
                    var currentEventIndices: [Int] = []

                    for (idx, unit) in group.units.enumerated() {
                        if unit == .tie {
                            if !currentEventIndices.isEmpty {
                                for evIdx in currentEventIndices {
                                    let ev = events[evIdx]
                                    events[evIdx] = PlaybackEvent(
                                        position: ev.position,
                                        duration: ev.duration + baseSlotDuration,
                                        content: ev.content,
                                        state: ev.state,
                                        lyric: ev.lyric,
                                        isLyricMelisma: ev.isLyricMelisma,
                                        stanzaLyrics: ev.stanzaLyrics
                                    )
                                }
                            } else if !events.isEmpty {
                                let lastPos = events.last!.position
                                var extendedIndices: [Int] = []
                                var i = events.count - 1
                                while i >= 0 && abs(events[i].position - lastPos) < 1e-6 {
                                    let ev = events[i]
                                    events[i] = PlaybackEvent(
                                        position: ev.position,
                                        duration: ev.duration + baseSlotDuration,
                                        content: ev.content,
                                        state: ev.state,
                                        lyric: ev.lyric,
                                        isLyricMelisma: ev.isLyricMelisma,
                                        stanzaLyrics: ev.stanzaLyrics
                                    )
                                    extendedIndices.append(i)
                                    i -= 1
                                }
                                currentEventIndices = extendedIndices
                            } else {
                                events.append(
                                    PlaybackEvent(
                                        position: position + Double(idx) * baseSlotDuration,
                                        duration: baseSlotDuration,
                                        content: .rest,
                                        state: state
                                    ))
                                currentEventIndices = [events.count - 1]
                            }
                        } else {
                            let slotPosition = position + Double(idx) * baseSlotDuration
                            let slotKey = LyricSlotKey(groupIndex: groupIndex, unitIndex: idx)
                            let activeLyricUnit = lyricMaps.activeBySlot[slotKey]
                            let stanzaMap = lyricMaps.stanzasBySlot[slotKey] ?? [:]
                            let eventLyric: LyricSyllable?
                            let eventMelisma: Bool
                            if unit == .rest {
                                eventLyric = nil
                                eventMelisma = false
                            } else {
                                switch activeLyricUnit {
                                case .syllable(let syl):
                                    eventLyric = syl
                                    eventMelisma = false
                                case .tie:
                                    eventLyric = nil
                                    eventMelisma = true
                                case .rest, .none:
                                    eventLyric = nil
                                    eventMelisma = false
                                }
                            }

                            var newIndices: [Int] = []
                            switch unit {
                            case .multiNote(let notes):
                                for note in notes {
                                    events.append(
                                        PlaybackEvent(
                                            position: slotPosition,
                                            duration: baseSlotDuration,
                                            content: .note(note),
                                            state: state,
                                            lyric: eventLyric,
                                            isLyricMelisma: eventMelisma,
                                            stanzaLyrics: stanzaMap
                                        ))
                                    newIndices.append(events.count - 1)
                                }
                            default:
                                if let content = unit.playbackContent {
                                    events.append(
                                        PlaybackEvent(
                                            position: slotPosition,
                                            duration: baseSlotDuration,
                                            content: content,
                                            state: state,
                                            lyric: eventLyric,
                                            isLyricMelisma: eventMelisma,
                                            stanzaLyrics: stanzaMap
                                        ))
                                    newIndices.append(events.count - 1)
                                }
                            }
                            currentEventIndices = newIndices
                        }
                    }
                }
                position += groupDuration
                sectionPosition += group.length
            }

            while !deferredTimeSignatures.isEmpty {
                let deferred = deferredTimeSignatures.removeFirst()
                state = deferred.kind.applied(to: state, fixedPitch: fixedPitch)
                directives.append(
                    PlaybackDirectiveEvent(
                        position: deferred.position,
                        kind: deferred.kind,
                        state: state
                    ))
            }

            while directiveIndex < sortedDirectives.count {
                let directive = sortedDirectives[directiveIndex]
                state = directive.kind.applied(to: state, fixedPitch: fixedPitch)
                directives.append(
                    PlaybackDirectiveEvent(position: position, kind: directive.kind, state: state))
                directiveIndex += 1
            }
        }

        return (events, directives, state, position - start)
    }

    private static func sortedAndDeduplicatedDirectives(
        _ directives: [PlaybackDirectiveEvent]
    ) -> [PlaybackDirectiveEvent] {
        var deduplicatedDirectives: [PlaybackDirectiveEvent] = []
        let sortedAllDirectives = directives.enumerated()
            .sorted {
                abs($0.element.position - $1.element.position) < 1e-6
                    ? $0.offset < $1.offset
                    : $0.element.position < $1.element.position
            }
            .map(\.element)
        var lastBreathPosition: Double?
        for dir in sortedAllDirectives {
            if dir.kind == .breathMark {
                if let prevPos = lastBreathPosition, abs(dir.position - prevPos) < 1e-6 {
                    continue
                }
                lastBreathPosition = dir.position
            }
            deduplicatedDirectives.append(dir)
        }

        return deduplicatedDirectives
    }

    /// Calculates total quarter-note duration of a section/paragraph name in a sheet,
    /// measured from the section's downbeat anchor (measure 0) to the latest ending note.
    public static func duration(of name: String, in sheet: Sheet, beat: Beat? = nil) -> Double {
        let baseName = Playback.parseSectionSelector(name).name
        let effectiveBeat = beat ?? sheet.beat
        let matching = sheet.entries.filter { $0.name == baseName }
        guard !matching.isEmpty else { return 0.0 }

        let ends = matching.map { paragraph in
            let paragraphBeat = entryInitialBeat(for: paragraph, in: sheet, fallback: effectiveBeat)
            let startBeats = Double(paragraph.start) * measureDuration(for: paragraphBeat)
            let noteDuration = paragraph.sections.reduce(0.0) { total, section in
                let unitDuration = 4.0 / Double(max(1, section.noteLength))
                return total
                    + section.unitGroups.reduce(0.0) {
                        $0 + Double(max(0, $1.length)) * unitDuration
                    }
            }
            return startBeats + noteDuration
        }
        return max(0.0, ends.max() ?? 0.0)
    }

    /// Calculates measure duration in quarter notes for a given beat signature.
    public static func measureDuration(for beat: Beat) -> Double {
        Double(max(1, beat.count)) * 4.0 / Double(max(1, beat.noteValue))
    }

    /// Calculates the global negative offset across all instruments in the score orders,
    /// ensuring all tracks share the exact same temporal alignment.
    public static func globalEarliestPosition(in inputSheet: Sheet) -> Double {
        let sheet = TmdMacroEvaluator.expandOrTrap(inputSheet)
        let orders = orders(for: sheet)
        var cursor = PlaybackOrderCursor(sheet: sheet)
        var minPosition = 0.0

        for order in orders {
            guard let target = cursor.visit(order) else { continue }
            let name = target.name
            let matchingParagraphs = sheet.entries.filter { $0.name == name }
            let paragraphDuration = duration(of: name, in: sheet, beat: cursor.state.timeSignature)
            for paragraph in matchingParagraphs {
                let entryBeat = entryInitialBeat(
                    for: paragraph, in: sheet, fallback: cursor.state.timeSignature)
                let start =
                    cursor.timelinePosition + Double(paragraph.start)
                    * measureDuration(for: entryBeat)
                if start < minPosition {
                    minPosition = start
                }
            }
            cursor.advance(by: paragraphDuration)
        }
        return minPosition
    }
}

extension Unit {
    fileprivate var playbackContent: PlaybackContent? {
        switch self {
        case .note(let note): .note(note)
        case .chord(let chord): .chord(chord)
        case .rest: .rest
        case .percussion(let pattern): .percussion(pattern)
        case .multiNote, .tie: nil
        }
    }
}

extension SectionDirectiveKind {
    fileprivate func applied(to state: PlaybackState, fixedPitch: Bool = false) -> PlaybackState {
        if fixedPitch {
            switch self {
            case .absoluteKey, .relativeKey, .fixedPitch:
                return state
            default:
                break
            }
        }
        return switch self {
        case .tempo(let value):
            PlaybackState(
                tempo: TmdPlaybackRenderer.clampTempo(value), keyOffset: state.keyOffset,
                declaredKey: state.declaredKey,
                timeSignature: state.timeSignature, dynamicLevel: state.dynamicLevel)
        case .relativeTempo(let value):
            PlaybackState(
                tempo: TmdPlaybackRenderer.clampTempo(state.tempo + value),
                keyOffset: state.keyOffset,
                declaredKey: state.declaredKey,
                timeSignature: state.timeSignature, dynamicLevel: state.dynamicLevel)
        case .absoluteKey(let value):
            PlaybackState(
                tempo: state.tempo, keyOffset: KeySignature(string: value).semitoneOffset,
                declaredKey: state.declaredKey,
                timeSignature: state.timeSignature, dynamicLevel: state.dynamicLevel)
        case .relativeKey(let value):
            PlaybackState(
                tempo: state.tempo, keyOffset: state.keyOffset + value,
                declaredKey: state.declaredKey,
                timeSignature: state.timeSignature, dynamicLevel: state.dynamicLevel)
        case .explicitKey(let key):
            // `key=` is notation metadata only. Unlike `?=` and relative
            // movable-do directives, it must not alter the sounding pitch
            // context.
            PlaybackState(
                tempo: state.tempo, keyOffset: state.keyOffset,
                declaredKey: key,
                timeSignature: state.timeSignature, dynamicLevel: state.dynamicLevel)
        case .dynamics(let mark):
            PlaybackState(
                tempo: state.tempo, keyOffset: state.keyOffset, declaredKey: state.declaredKey,
                timeSignature: state.timeSignature,
                dynamicLevel: mark)
        case .fixedPitch:
            PlaybackState(
                tempo: state.tempo, keyOffset: 0, declaredKey: state.declaredKey,
                timeSignature: state.timeSignature,
                dynamicLevel: state.dynamicLevel)
        case .timeSignature(let beat):
            PlaybackState(
                tempo: state.tempo, keyOffset: state.keyOffset, declaredKey: state.declaredKey,
                timeSignature: beat,
                dynamicLevel: state.dynamicLevel)
        case .breathMark:
            state
        }
    }
}
