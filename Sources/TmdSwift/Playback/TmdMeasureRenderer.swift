import Foundation

/// Standard musical notation duration representations.
public struct NotationDuration: Equatable, Sendable {
    public let baseDenominator: Int  // 1, 2, 4, 8, 16, 32, 64
    public let isDotted: Bool
    public let quarterValue: Double

    public init(baseDenominator: Int, isDotted: Bool, quarterValue: Double) {
        self.baseDenominator = baseDenominator
        self.isDotted = isDotted
        self.quarterValue = quarterValue
    }

    /// Predefined standard notation duration atoms (powers-of-2 and single-dotted values).
    public static let standardValues: [NotationDuration] = [
        NotationDuration(baseDenominator: 1, isDotted: false, quarterValue: 4.0),
        NotationDuration(baseDenominator: 2, isDotted: true, quarterValue: 3.0),
        NotationDuration(baseDenominator: 2, isDotted: false, quarterValue: 2.0),
        NotationDuration(baseDenominator: 4, isDotted: true, quarterValue: 1.5),
        NotationDuration(baseDenominator: 4, isDotted: false, quarterValue: 1.0),
        NotationDuration(baseDenominator: 8, isDotted: true, quarterValue: 0.75),
        NotationDuration(baseDenominator: 8, isDotted: false, quarterValue: 0.5),
        NotationDuration(baseDenominator: 16, isDotted: true, quarterValue: 0.375),
        NotationDuration(baseDenominator: 16, isDotted: false, quarterValue: 0.25),
        NotationDuration(baseDenominator: 32, isDotted: true, quarterValue: 0.1875),
        NotationDuration(baseDenominator: 32, isDotted: false, quarterValue: 0.125),
        NotationDuration(baseDenominator: 64, isDotted: false, quarterValue: 0.0625),
    ]

    /// Decomposes any duration (in quarter-note units) into standard notation values.
    public static func decompose(quarterNotes: Double) -> [NotationDuration] {
        var remaining = quarterNotes
        var result: [NotationDuration] = []
        let epsilon = 1e-4

        while remaining > epsilon {
            var matched = false
            for standard in standardValues {
                if remaining >= standard.quarterValue - epsilon {
                    result.append(standard)
                    remaining -= standard.quarterValue
                    matched = true
                    break
                }
            }
            if !matched {
                // If smaller than 64th note, append a 64th note and finish
                if remaining > 0 {
                    result.append(
                        NotationDuration(baseDenominator: 64, isDotted: false, quarterValue: 0.0625)
                    )
                }
                break
            }
        }
        return result.isEmpty
            ? [NotationDuration(baseDenominator: 4, isDotted: false, quarterValue: 1.0)] : result
    }
}

/// Represents an atomic or split musical event positioned within a measure.
public struct MeasureEvent: Equatable, Sendable {
    public let startOffset: Double
    public let duration: Double
    public let content: PlaybackContent
    public let tieStart: Bool
    public let tieStop: Bool
    public let state: PlaybackState
    public let lyric: LyricSyllable?
    public let isLyricMelisma: Bool
    public let stanzaLyrics: [Int: LyricSoundingUnit]
    public let hasBreathMark: Bool

    public init(
        startOffset: Double,
        duration: Double,
        content: PlaybackContent,
        tieStart: Bool = false,
        tieStop: Bool = false,
        state: PlaybackState,
        lyric: LyricSyllable? = nil,
        isLyricMelisma: Bool = false,
        stanzaLyrics: [Int: LyricSoundingUnit] = [:],
        hasBreathMark: Bool = false
    ) {
        self.startOffset = startOffset
        self.duration = duration
        self.content = content
        self.tieStart = tieStart
        self.tieStop = tieStop
        self.state = state
        self.lyric = lyric
        self.isLyricMelisma = isLyricMelisma
        self.stanzaLyrics = stanzaLyrics
        self.hasBreathMark = hasBreathMark
    }
}

/// A structural barline assigned by the engraving planner.
public enum EngravingBarline: Equatable, Sendable {
    case regular
    case sectionDouble
    case finalHeavy
    case repeatForward
    case repeatBackward(times: Int)
    case voltaStart(number: Int)
    case voltaStop(number: Int)
    case voltaDiscontinue(number: Int)
}

/// Represents a discrete measure in a score for engraving and notation.
public struct Measure: Equatable, Sendable {
    public let index: Int
    public let startTime: Double
    public let nominalDuration: Double
    public let timeSignature: Beat
    public let tempo: Double
    public let keyOffset: Int
    public let declaredKey: String?
    public let events: [MeasureEvent]
    public let directives: [PlaybackDirectiveEvent]
    /// Source-order and engraving information used by notation exporters.
    public let sectionName: String?
    public let repeatStart: Bool
    public let repeatCount: Int
    public let repeatEndCount: Int
    public let foldedIntoRepeat: Bool
    public let isPickup: Bool
    public let scoreEnd: Bool
    public let sectionEnd: Bool
    public let voltaStartNumber: Int?
    public let voltaEndNumber: Int?

    public init(
        index: Int,
        startTime: Double,
        nominalDuration: Double,
        timeSignature: Beat,
        tempo: Double,
        keyOffset: Int,
        declaredKey: String? = nil,
        events: [MeasureEvent],
        directives: [PlaybackDirectiveEvent] = [],
        sectionName: String? = nil,
        repeatStart: Bool = false,
        repeatCount: Int = 0,
        repeatEndCount: Int = 0,
        foldedIntoRepeat: Bool = false,
        isPickup: Bool = false,
        scoreEnd: Bool = false,
        sectionEnd: Bool = false,
        voltaStartNumber: Int? = nil,
        voltaEndNumber: Int? = nil
    ) {
        self.index = index
        self.startTime = startTime
        self.nominalDuration = nominalDuration
        self.timeSignature = timeSignature
        self.tempo = tempo
        self.keyOffset = keyOffset
        self.declaredKey = declaredKey
        self.events = events
        self.directives = directives
        self.sectionName = sectionName
        self.repeatStart = repeatStart
        self.repeatCount = repeatCount
        self.repeatEndCount = repeatEndCount
        self.foldedIntoRepeat = foldedIntoRepeat
        self.isPickup = isPickup
        self.scoreEnd = scoreEnd
        self.sectionEnd = sectionEnd
        self.voltaStartNumber = voltaStartNumber
        self.voltaEndNumber = voltaEndNumber
    }

    /// Groups events in the measure that start at the same offset (within `1e-4` quarter notes)
    /// into simultaneous event groups (such as `.multiNote` dyads/chords).
    public var simultaneousEventGroups: [[MeasureEvent]] {
        var groups: [[MeasureEvent]] = []
        for ev in events {
            if let lastGroup = groups.last,
                let firstInLast = lastGroup.first,
                abs(ev.startOffset - firstInLast.startOffset) < 1e-4
            {
                groups[groups.count - 1].append(ev)
            } else {
                groups.append([ev])
            }
        }
        return groups
    }

    public var leftBarline: EngravingBarline {
        if let number = voltaStartNumber { return .voltaStart(number: number) }
        if repeatStart { return .repeatForward }
        return .regular
    }

    public var rightBarline: EngravingBarline {
        if let number = voltaEndNumber {
            return number == 1
                ? .voltaStop(number: number)
                : .voltaDiscontinue(number: number)
        }
        if repeatEndCount > 1 { return .repeatBackward(times: repeatEndCount) }
        if scoreEnd { return .finalHeavy }
        if sectionEnd { return .sectionDouble }
        return .regular
    }

    fileprivate func withEvents(_ events: [MeasureEvent]) -> Measure {
        Measure(index: index, startTime: startTime, nominalDuration: nominalDuration,
            timeSignature: timeSignature, tempo: tempo, keyOffset: keyOffset,
            declaredKey: declaredKey, events: events, directives: directives,
            sectionName: sectionName, repeatStart: repeatStart, repeatCount: repeatCount,
            repeatEndCount: repeatEndCount, foldedIntoRepeat: foldedIntoRepeat,
            isPickup: isPickup, scoreEnd: scoreEnd, sectionEnd: sectionEnd,
            voltaStartNumber: voltaStartNumber, voltaEndNumber: voltaEndNumber)
    }

    fileprivate func withEngraving(
        sectionName: String?, repeatStart: Bool, repeatCount: Int,
        repeatEndCount: Int, foldedIntoRepeat: Bool, scoreEnd: Bool,
        sectionEnd: Bool? = nil, voltaStartNumber: Int? = nil, voltaEndNumber: Int? = nil
    ) -> Measure {
        Measure(index: index, startTime: startTime, nominalDuration: nominalDuration,
            timeSignature: timeSignature, tempo: tempo, keyOffset: keyOffset,
            declaredKey: declaredKey,
            events: events, directives: directives, sectionName: sectionName,
            repeatStart: repeatStart, repeatCount: repeatCount,
            repeatEndCount: repeatEndCount, foldedIntoRepeat: foldedIntoRepeat,
            isPickup: isPickup,
            scoreEnd: scoreEnd, sectionEnd: sectionEnd ?? self.sectionEnd,
            voltaStartNumber: voltaStartNumber,
            voltaEndNumber: voltaEndNumber)
    }
}

/// Renders format-independent timeline events into discrete, duration-conserved measures.
public enum TmdMeasureRenderer {

    /// Renders an instrument track into an array of strictly bounded measures.
    public static func renderMeasures(
        sheet inputSheet: Sheet, instrument: String, flattenRepeats: Bool = false
    ) -> [Measure] {
        let sheet = TmdMacroEvaluator.expandOrTrap(inputSheet)
        let hasExplicitStanzaPlayback = sheet.effectivePlaybackOrders.contains { order in
            guard case .name(let rawName) = order else { return false }
            return Playback.parseSectionSelector(rawName).stanza != nil
        }
        let measures = renderMeasures(
            sheet: sheet, instrument: instrument, applyEngraving: true,
            preservePickup: flattenRepeats)
        let sourceMeasures = (flattenRepeats && hasExplicitStanzaPlayback)
            ? renderMeasures(
                sheet: sheet, instrument: instrument, applyEngraving: false,
                preservePickup: true)
            : measures
        return flattenRepeats
            ? flatten(
                connectSectionBoundaryTies(sourceMeasures, sheet: sheet),
                expandImplicitStanzas: !hasExplicitStanzaPlayback)
            : measures
    }

    /// Renders and annotates every assigned instrument track in one shared pass.
    /// Exporters should use this when they need multiple tracks so cross-track engraving
    /// equivalence does not repeatedly rebuild the same raw timelines.
    public static func renderMeasuresByInstrument(
        sheet inputSheet: Sheet, flattenRepeats: Bool = false
    ) -> [String: [Measure]] {
        let sheet = TmdMacroEvaluator.expandOrTrap(inputSheet)
        let hasExplicitStanzaPlayback = sheet.effectivePlaybackOrders.contains { order in
            guard case .name(let rawName) = order else { return false }
            return Playback.parseSectionSelector(rawName).stanza != nil
        }
        let instruments = sheet.distinctInstruments(fallbackToDefault: true)
        let rawMeasures = Dictionary(uniqueKeysWithValues: instruments.map { instrument in
            (instrument, renderMeasures(
                sheet: sheet, instrument: instrument, applyEngraving: false,
                preservePickup: flattenRepeats))
        })
        let annotated = Dictionary(uniqueKeysWithValues: instruments.map { instrument in
            let others = instruments
                .filter { $0.caseInsensitiveCompare(instrument) != .orderedSame }
                .compactMap { rawMeasures[$0] }
            if flattenRepeats && hasExplicitStanzaPlayback {
                return (instrument, rawMeasures[instrument] ?? [])
            }
            return (
                instrument,
                annotateEngraving(
                    rawMeasures[instrument] ?? [], sheet: sheet, instrument: instrument,
                    preRenderedOtherTrackMeasures: others,
                    preservePickup: flattenRepeats)
            )
        })
        guard flattenRepeats else { return annotated }
        return annotated.mapValues {
            flatten(
                connectSectionBoundaryTies($0, sheet: sheet),
                expandImplicitStanzas: !hasExplicitStanzaPlayback)
        }
    }

    /// Converts engraving metadata into a literal playback timeline for structured exporters.
    /// Explicit occurrences retain every rendered measure; implicit multi-stanza sections are
    /// duplicated once per stanza and each copy receives only its active lyric.
    private static func flatten(
        _ measures: [Measure], expandImplicitStanzas: Bool = true
    ) -> [Measure] {
        guard !measures.isEmpty else { return measures }
        var output: [Measure] = []
        var index = 0
        while index < measures.count {
            let measure = measures[index]
            guard measure.repeatStart, !measure.foldedIntoRepeat else {
                output.append(normalize(measure, index: output.count, scoreEnd: false))
                index += 1
                continue
            }
            var end = index
            while end < measures.count,
                  measures[end].repeatEndCount <= 1 { end += 1 }
            guard end < measures.count else {
                output.append(normalize(measure, index: output.count, scoreEnd: false))
                index += 1
                continue
            }
            let range = Array(measures[index...end])
            let stanzas = Set(range.flatMap { $0.events.flatMap { $0.stanzaLyrics.keys } }).sorted()
            if stanzas.count > 1,
                (expandImplicitStanzas || range.allSatisfy({ !$0.foldedIntoRepeat })) {
                if expandImplicitStanzas {
                    for stanza in stanzas {
                        output.append(contentsOf: range.map {
                            normalize(selectStanza($0, stanza: stanza), index: output.count, scoreEnd: false)
                        })
                    }
                } else {
                    let passCount = max(range.first?.repeatCount ?? 0, stanzas.count)
                    let passLength = max(1, range.count / passCount)
                    for pass in 0..<passCount {
                        let stanza = stanzas[min(pass, stanzas.count - 1)]
                        let start = pass * passLength
                        let end = min(range.count, start + passLength)
                        if start >= end { break }
                        output.append(contentsOf: range[start..<end].map {
                            normalize(selectStanza($0, stanza: stanza), index: output.count, scoreEnd: false)
                        })
                    }
                }
            } else {
                output.append(contentsOf: range.map {
                    normalize($0, index: output.count, scoreEnd: false)
                })
            }
            index = end + 1
        }
        return output.enumerated().map { offset, measure in
            normalize(measure, index: offset, scoreEnd: offset == output.count - 1)
        }
    }

    private static func selectStanza(_ measure: Measure, stanza: Int) -> Measure {
        let events = measure.events.map { event -> MeasureEvent in
            guard !event.stanzaLyrics.isEmpty else { return event }
            let unit = event.stanzaLyrics[stanza]
            switch unit {
            case .syllable(let lyric):
                return MeasureEvent(startOffset: event.startOffset, duration: event.duration,
                    content: event.content, tieStart: event.tieStart, tieStop: event.tieStop,
                    state: event.state, lyric: lyric, isLyricMelisma: false,
                    hasBreathMark: event.hasBreathMark)
            case .tie:
                return MeasureEvent(startOffset: event.startOffset, duration: event.duration,
                    content: event.content, tieStart: event.tieStart, tieStop: event.tieStop,
                    state: event.state, isLyricMelisma: true,
                    hasBreathMark: event.hasBreathMark)
            case .rest:
                return MeasureEvent(startOffset: event.startOffset, duration: event.duration,
                    content: event.content, tieStart: event.tieStart, tieStop: event.tieStop,
                    state: event.state, hasBreathMark: event.hasBreathMark)
            case nil:
                return event
            }
        }
        return Measure(index: measure.index, startTime: measure.startTime,
            nominalDuration: measure.nominalDuration, timeSignature: measure.timeSignature,
            tempo: measure.tempo, keyOffset: measure.keyOffset, declaredKey: measure.declaredKey,
            events: events, directives: measure.directives, sectionName: measure.sectionName,
            repeatStart: measure.repeatStart, repeatCount: measure.repeatCount,
            repeatEndCount: measure.repeatEndCount, foldedIntoRepeat: measure.foldedIntoRepeat,
            isPickup: measure.isPickup,
            scoreEnd: measure.scoreEnd, sectionEnd: measure.sectionEnd,
            voltaStartNumber: measure.voltaStartNumber, voltaEndNumber: measure.voltaEndNumber)
    }

    private static func normalize(_ measure: Measure, index: Int, scoreEnd: Bool) -> Measure {
        Measure(index: index, startTime: measure.startTime, nominalDuration: measure.nominalDuration,
            timeSignature: measure.timeSignature, tempo: measure.tempo, keyOffset: measure.keyOffset,
            declaredKey: measure.declaredKey, events: measure.events, directives: measure.directives,
            sectionName: measure.sectionName, isPickup: measure.isPickup,
            scoreEnd: scoreEnd, sectionEnd: measure.sectionEnd)
    }

    private static func renderMeasures(
        sheet: Sheet, instrument: String, applyEngraving: Bool, preservePickup: Bool = false
    ) -> [Measure] {
        let timeline = TmdPlaybackRenderer.render(sheet: sheet, instrument: instrument)
        let defaultBeat =
            sheet.beat.count > 0 && sheet.beat.noteValue > 0
            ? sheet.beat : Beat(count: 4, noteValue: 4)
        let totalDuration = timeline.duration

        // Pre-build unified score-level measure intervals
        struct Interval {
            let start: Double
            let end: Double
            let duration: Double
            let beat: Beat
        }

        var intervals: [Interval] = []
        var curStart = 0.0
        var curBeat = defaultBeat

        let pickupDuration = preservePickup
            ? initialPickupDuration(sheet: sheet, fallback: defaultBeat)
            : nil
        if let pickupDuration {
            intervals.append(
                Interval(start: 0.0, end: pickupDuration, duration: pickupDuration, beat: curBeat))
            curStart = pickupDuration
        }

        let timeSigDirectives = buildScoreTimeSignatures(sheet: sheet, defaultBeat: defaultBeat)
        var nextDirectiveIndex = 0

        while curStart < totalDuration - 1e-6 || intervals.isEmpty {
            while nextDirectiveIndex < timeSigDirectives.count,
                timeSigDirectives[nextDirectiveIndex].position <= curStart + 1e-6
            {
                curBeat = timeSigDirectives[nextDirectiveIndex].beat
                nextDirectiveIndex += 1
            }
            var dur = Double(max(1, curBeat.count)) * 4.0 / Double(max(1, curBeat.noteValue))
            var curEnd = curStart + dur
            if nextDirectiveIndex < timeSigDirectives.count {
                let nextPos = timeSigDirectives[nextDirectiveIndex].position
                if nextPos > curStart + 1e-6 && nextPos < curEnd - 1e-6 {
                    curEnd = nextPos
                    dur = curEnd - curStart
                }
            }
            intervals.append(Interval(start: curStart, end: curEnd, duration: dur, beat: curBeat))
            curStart = curEnd
        }

        var measures: [Measure] = []
        var activeState = PlaybackState(
            tempo: sheet.speed > 0
                ? TmdPlaybackRenderer.clampTempo(sheet.speed)
                : TmdPlaybackRenderer.defaultTempoBPM,
            keyOffset: sheet.keySignature.semitoneOffset,
            declaredKey: sheet.declaredKey,
            timeSignature: defaultBeat
        )
        var prevMeasureBeat = defaultBeat

        for (mIdx, interval) in intervals.enumerated() {
            let mStart = interval.start
            let mEnd = interval.end
            let mDuration = interval.duration
            let mBeat = interval.beat

            let rawDirectivesInMeasure = timeline.directives.filter {
                $0.position >= mStart && $0.position < mEnd
            }

            let epsilon = 1e-4
            activeState = PlaybackState(
                tempo: activeState.tempo,
                keyOffset: activeState.keyOffset,
                declaredKey: activeState.declaredKey,
                timeSignature: mBeat,
                dynamicLevel: activeState.dynamicLevel
            )
            for dir in rawDirectivesInMeasure where dir.position <= mStart + epsilon {
                activeState = PlaybackState(
                    tempo: dir.state.tempo,
                    keyOffset: dir.state.keyOffset,
                    declaredKey: dir.state.declaredKey,
                    timeSignature: mBeat,
                    dynamicLevel: dir.state.dynamicLevel
                )
            }

            var directivesInMeasure = rawDirectivesInMeasure.filter {
                if case .timeSignature = $0.kind { return false }
                return true
            }
            if (mIdx == 0 && mBeat != defaultBeat) || (mIdx > 0 && mBeat != prevMeasureBeat) {
                directivesInMeasure.insert(
                    PlaybackDirectiveEvent(
                        position: mStart,
                        kind: .timeSignature(mBeat),
                        state: activeState
                    ),
                    at: 0
                )
            }
            prevMeasureBeat = mBeat

            // Find overlapping playback events (sounding events first, then non-overlapping rests)
            var rawMeasureEvents: [MeasureEvent] = []
            for event in timeline.events where event.content.isSounding {
                let evStart = event.position
                let evEnd = event.position + event.duration
                if evEnd <= mStart + 1e-6 || evStart >= mEnd - 1e-6 {
                    continue
                }

                let clStart = max(mStart, evStart)
                let clEnd = min(mEnd, evEnd)
                let clDur = clEnd - clStart
                if clDur <= 1e-6 { continue }

                let isNote = event.content.isNote
                let tieStop = isNote && (evStart < mStart - 1e-6)
                let tieStart = isNote && (evEnd > mEnd + 1e-6)
                let sliceLyric: LyricSyllable? = tieStop ? nil : event.lyric
                let sliceMelisma: Bool =
                    tieStop ? (event.lyric != nil || event.isLyricMelisma) : event.isLyricMelisma
                let sliceStanzas: [Int: LyricSoundingUnit] =
                    tieStop
                    ? event.stanzaLyrics.mapValues { unit in
                        switch unit {
                        case .syllable, .tie: return .tie
                        case .rest: return .rest
                        }
                    }
                    : event.stanzaLyrics

                rawMeasureEvents.append(
                    MeasureEvent(
                        startOffset: clStart - mStart,
                        duration: clDur,
                        content: event.content,
                        tieStart: tieStart,
                        tieStop: tieStop,
                        state: event.state,
                        lyric: sliceLyric,
                        isLyricMelisma: sliceMelisma,
                        stanzaLyrics: sliceStanzas
                    ))
            }

            for event in timeline.events where !event.content.isSounding {
                let evStart = event.position
                let evEnd = event.position + event.duration
                if evEnd <= mStart + 1e-6 || evStart >= mEnd - 1e-6 {
                    continue
                }

                let clStart = max(mStart, evStart)
                let clEnd = min(mEnd, evEnd)
                let clDur = clEnd - clStart
                if clDur <= 1e-6 { continue }

                let relStart = clStart - mStart
                let relEnd = relStart + clDur
                let overlapsExisting = rawMeasureEvents.contains { existing in
                    let exStart = existing.startOffset
                    let exEnd = exStart + existing.duration
                    return relStart < exEnd - epsilon && relEnd > exStart + epsilon
                }
                if !overlapsExisting {
                    rawMeasureEvents.append(
                        MeasureEvent(
                            startOffset: relStart,
                            duration: clDur,
                            content: event.content,
                            tieStart: false,
                            tieStop: false,
                            state: event.state
                        ))
                }
            }

            rawMeasureEvents.sort { $0.startOffset < $1.startOffset }
            let hasChordEvent = rawMeasureEvents.contains {
                if case .chord = $0.content { return true }
                return false
            }
            if !hasChordEvent {
                for i in rawMeasureEvents.indices {
                    let ev = rawMeasureEvents[i]
                    if let nextEv = rawMeasureEvents[(i + 1)...].first(where: {
                        $0.startOffset > ev.startOffset + epsilon
                    }) {
                        let maxDur = nextEv.startOffset - ev.startOffset
                        if ev.duration > maxDur + epsilon {
                            rawMeasureEvents[i] = MeasureEvent(
                                startOffset: ev.startOffset,
                                duration: maxDur,
                                content: ev.content,
                                tieStart: false,
                                tieStop: ev.tieStop,
                                state: ev.state,
                                lyric: ev.lyric,
                                isLyricMelisma: ev.isLyricMelisma,
                                stanzaLyrics: ev.stanzaLyrics
                            )
                        }
                    }
                }
            }

            // Fill gaps with rests to guarantee conservation of measure duration
            var paddedEvents: [MeasureEvent] = []
            var cursor = 0.0
            let state =
                (rawMeasureEvents.first.map { $0.startOffset <= epsilon } ?? false)
                ? rawMeasureEvents.first!.state : activeState

            for ev in rawMeasureEvents {
                let gap = ev.startOffset - cursor
                if gap > epsilon {
                    paddedEvents.append(
                        MeasureEvent(
                            startOffset: cursor,
                            duration: gap,
                            content: .rest,
                            state: state
                        ))
                }
                paddedEvents.append(ev)
                cursor = max(cursor, ev.startOffset + ev.duration)
            }

            let trailingGap = mDuration - cursor
            if trailingGap > epsilon {
                paddedEvents.append(
                    MeasureEvent(
                        startOffset: cursor,
                        duration: trailingGap,
                        content: .rest,
                        state: state
                    ))
            }

            measures.append(
                Measure(
                    index: mIdx,
                    startTime: mStart,
                    nominalDuration: mDuration,
                    timeSignature: mBeat,
                    tempo: state.tempo,
                    keyOffset: state.keyOffset,
                    declaredKey: state.declaredKey,
                    events: paddedEvents,
                    directives: directivesInMeasure.filter { $0.kind != .breathMark },
                    isPickup: mIdx == 0 && pickupDuration != nil
                ))

            if let lastEvent = rawMeasureEvents.last {
                activeState = lastEvent.state
            }
            if let lastDirective = rawDirectivesInMeasure.last {
                let lastEventPos = rawMeasureEvents.last.map { mStart + $0.startOffset } ?? -1.0
                if lastDirective.position >= lastEventPos - epsilon {
                    activeState = lastDirective.state
                }
            }
            activeState = PlaybackState(
                tempo: activeState.tempo,
                keyOffset: activeState.keyOffset,
                declaredKey: activeState.declaredKey,
                timeSignature: mBeat,
                dynamicLevel: activeState.dynamicLevel
            )
        }

        attachBreathMarks(
            to: &measures,
            directives: timeline.directives,
            sheet: sheet,
            instrument: instrument
        )

        return applyEngraving
            ? annotateEngraving(measures, sheet: sheet, instrument: instrument,
                preservePickup: preservePickup)
            : measures
    }

    /// Attaches deduplicated `.breathMark` directives to the immediately preceding sounding melodic note
    /// (including across non-initial barlines), ignoring breath marks on chord/percussion tracks or
    /// without a preceding sounding melodic note.
    private static func attachBreathMarks(
        to measures: inout [Measure],
        directives: [PlaybackDirectiveEvent],
        sheet: Sheet,
        instrument: String
    ) {
        guard !measures.isEmpty else { return }
        guard !Sheet.isChordSymbolTrack(instrument),
            !sheet.isPercussionTrack(instrument: instrument)
        else { return }

        let epsilon = 1e-4
        let rawBreathPositions = directives
            .filter { $0.kind == .breathMark }
            .map(\.position)
            .sorted()
        guard !rawBreathPositions.isEmpty else { return }

        var breathPositions: [Double] = []
        for pos in rawBreathPositions {
            if let last = breathPositions.last, abs(pos - last) < epsilon {
                continue
            }
            breathPositions.append(pos)
        }

        for breathPos in breathPositions {
            // Find the latest event strictly starting before breathPos across all measures.
            var foundMeasureIdx: Int?
            var foundStartOffset: Double?
            outer: for mIdx in measures.indices.reversed() {
                let measure = measures[mIdx]
                for evIdx in measure.events.indices.reversed() {
                    let ev = measure.events[evIdx]
                    let absStart = measure.startTime + ev.startOffset
                    if absStart < breathPos - epsilon {
                        foundMeasureIdx = mIdx
                        foundStartOffset = ev.startOffset
                        break outer
                    }
                }
            }

            guard let mIdx = foundMeasureIdx, let targetOffset = foundStartOffset else {
                continue
            }
            let measure = measures[mIdx]
            // Inspect the simultaneous event group at targetOffset: attach only if it is a sounding melodic note.
            if let primaryNoteIdx = measure.events.firstIndex(where: {
                abs($0.startOffset - targetOffset) < epsilon && $0.content.isNote
            }) {
                var updatedEvents = measure.events
                let ev = updatedEvents[primaryNoteIdx]
                updatedEvents[primaryNoteIdx] = MeasureEvent(
                    startOffset: ev.startOffset,
                    duration: ev.duration,
                    content: ev.content,
                    tieStart: ev.tieStart,
                    tieStop: ev.tieStop,
                    state: ev.state,
                    lyric: ev.lyric,
                    isLyricMelisma: ev.isLyricMelisma,
                    stanzaLyrics: ev.stanzaLyrics,
                    hasBreathMark: true
                )
                measures[mIdx] = measure.withEvents(updatedEvents)
            }
        }
    }

    private static func initialPickupDuration(sheet: Sheet, fallback: Beat) -> Double? {
        guard TmdPlaybackRenderer.globalEarliestPosition(in: sheet) < -1e-6 else { return nil }
        for entry in sheet.entries where !entry.isPrototype && entry.start < 0 {
            guard let section = entry.sections.first else { continue }
            let beat = TmdPlaybackRenderer.entryInitialBeat(for: entry, in: sheet, fallback: fallback)
            let expectedUnits = Double(max(1, beat.count * section.noteLength))
                / Double(max(1, beat.noteValue))
            let totalUnits = section.unitGroups.reduce(0) { $0 + max(0, $1.length) }
            let firstBoundary = section.barlinePositions.first(where: { $0 > 0 }) ?? totalUnits
            guard firstBoundary > 0, Double(firstBoundary) < expectedUnits - 1e-6 else { continue }
            return Double(firstBoundary) * 4.0 / Double(max(1, section.noteLength))
        }
        return nil
    }

    private static func connectSectionBoundaryTies(_ measures: [Measure], sheet: Sheet) -> [Measure] {
        var result = measures
        for index in 0..<(max(0, result.count - 1)) {
            let previous = result[index]
            let next = result[index + 1]
            guard let previousSection = previous.sectionName,
                let nextSection = next.sectionName,
                previousSection != nextSection,
                sheet.entries.contains(where: {
                    !$0.isPrototype && $0.name == nextSection && $0.start < 0
                }) else { continue }

            var previousEvents = previous.events
            var nextEvents = next.events
            for previousIndex in previousEvents.indices {
                let previousEvent = previousEvents[previousIndex]
                guard previousEvent.content.isNote,
                    abs(previousEvent.startOffset + previousEvent.duration - previous.nominalDuration) <= 1e-6
                else { continue }
                guard let nextIndex = nextEvents.firstIndex(where: {
                    $0.content == previousEvent.content && $0.content.isNote &&
                        $0.startOffset <= 1e-6
                }) else { continue }
                previousEvents[previousIndex] = MeasureEvent(
                    startOffset: previousEvent.startOffset, duration: previousEvent.duration,
                    content: previousEvent.content, tieStart: true, tieStop: previousEvent.tieStop,
                    state: previousEvent.state, lyric: previousEvent.lyric,
                    isLyricMelisma: previousEvent.isLyricMelisma,
                    stanzaLyrics: previousEvent.stanzaLyrics,
                    hasBreathMark: previousEvent.hasBreathMark)
                let nextEvent = nextEvents[nextIndex]
                nextEvents[nextIndex] = MeasureEvent(
                    startOffset: nextEvent.startOffset, duration: nextEvent.duration,
                    content: nextEvent.content, tieStart: nextEvent.tieStart, tieStop: true,
                    state: nextEvent.state, lyric: nextEvent.lyric,
                    isLyricMelisma: nextEvent.isLyricMelisma,
                    stanzaLyrics: nextEvent.stanzaLyrics,
                    hasBreathMark: nextEvent.hasBreathMark)
            }
            result[index] = previous.withEvents(previousEvents)
            result[index + 1] = next.withEvents(nextEvents)
        }
        return result
    }

    /// Adds source-order engraving metadata while preserving the complete playback timeline.
    /// Consecutive identical section selections are notation repeats; the later playback
    /// occurrences remain available to playback clients but are hidden by exporters.
    private static func annotateEngraving(
        _ measures: [Measure], sheet: Sheet, instrument: String,
        preRenderedOtherTrackMeasures: [[Measure]]? = nil, preservePickup: Bool = false
    ) -> [Measure] {
        guard !measures.isEmpty else { return measures }
        var result = measures
        let otherTrackNames = sheet.distinctInstruments(fallbackToDefault: false)
            .filter { $0.caseInsensitiveCompare(instrument) != .orderedSame }
        var otherTrackMeasures = preRenderedOtherTrackMeasures
        func crossTrackEquivalent(_ lhs: Range<Int>, _ rhs: Range<Int>) -> Bool {
            guard !otherTrackNames.isEmpty else { return true }
            if otherTrackMeasures == nil {
                otherTrackMeasures = otherTrackNames.map {
                    renderMeasures(sheet: sheet, instrument: $0, applyEngraving: false,
                        preservePickup: preservePickup)
                }
            }
            return engravingEquivalentAcrossTracks(otherTrackMeasures!, lhs, rhs)
        }
        var cursor = 0
        var occurrences: [(name: String, stanza: Int?, range: Range<Int>)] = []
        for order in sheet.effectivePlaybackOrders {
            guard case .name(let rawName) = order else { continue }
            let name = Playback.parseSectionSelector(rawName).name
            let stanza = Playback.parseSectionSelector(rawName).stanza
            let duration = TmdPlaybackRenderer.duration(of: name, in: sheet)
            let start = cursor
            guard start < measures.count else { break }
            while cursor < measures.count,
                measures[cursor].startTime < Double.greatestFiniteMagnitude,
                measures[cursor].startTime < (measures[start].startTime + duration - 1e-5)
            { cursor += 1 }
            if cursor > start { occurrences.append((name, stanza, start..<cursor)) }
        }
        if occurrences.isEmpty { return result }
        var occurrenceIndex = 0
        while occurrenceIndex < occurrences.count {
            let occurrence = occurrences[occurrenceIndex]
            for measureIndex in occurrence.range {
                result[measureIndex] = result[measureIndex].withEngraving(
                    sectionName: occurrence.name, repeatStart: false, repeatCount: 0,
                    repeatEndCount: 0, foldedIntoRepeat: result[measureIndex].foldedIntoRepeat,
                    scoreEnd: measureIndex == measures.count - 1,
                    sectionEnd: measureIndex == occurrence.range.upperBound - 1
                        && occurrence.range.upperBound < measures.count)
            }
            var next = occurrenceIndex + 1
            var repeatCount = 1
            while next < occurrences.count,
                occurrences[next].name == occurrence.name,
                engravingEquivalent(measures, occurrence.range, occurrences[next].range),
                crossTrackEquivalent(occurrence.range, occurrences[next].range)
            {
                repeatCount += 1
                mergeLyrics(from: occurrences[next], into: occurrence, result: &result)
                for measureIndex in occurrences[next].range {
                    result[measureIndex] = result[measureIndex].withEngraving(
                        sectionName: occurrence.name, repeatStart: false, repeatCount: 0,
                        repeatEndCount: 0, foldedIntoRepeat: true,
                        scoreEnd: measureIndex == measures.count - 1)
                }
                next += 1
            }
            if repeatCount > 1 {
                let first = occurrence.range.lowerBound
                let last = occurrence.range.upperBound - 1
                result[first] = result[first].withEngraving(
                    sectionName: occurrence.name, repeatStart: true, repeatCount: repeatCount,
                    repeatEndCount: 0, foldedIntoRepeat: false, scoreEnd: result[first].scoreEnd)
                result[last] = result[last].withEngraving(
                    sectionName: occurrence.name, repeatStart: result[last].repeatStart,
                    repeatCount: result[last].repeatCount, repeatEndCount: repeatCount,
                    foldedIntoRepeat: false, scoreEnd: result[last].scoreEnd)
            } else if occurrence.stanza == nil && stanzaCount(for: occurrence.name, in: sheet) > 1 {
                let count = stanzaCount(for: occurrence.name, in: sheet)
                var rangeStart: Int?
                var lastNumberedMeasure: Int?
                for measureIndex in occurrence.range.lowerBound...occurrence.range.upperBound - 1 {
                    let hasMultipleStanzas = result[measureIndex].events.contains {
                        $0.stanzaLyrics.count > 1
                    }
                    let hasAnyStanza = result[measureIndex].events.contains {
                        !$0.stanzaLyrics.isEmpty
                    }
                    if hasMultipleStanzas {
                        if rangeStart == nil { rangeStart = measureIndex }
                        lastNumberedMeasure = measureIndex
                    } else if hasAnyStanza, let first = rangeStart,
                        let last = lastNumberedMeasure {
                        result[first] = result[first].withEngraving(
                            sectionName: occurrence.name, repeatStart: true, repeatCount: count,
                            repeatEndCount: 0, foldedIntoRepeat: false, scoreEnd: result[first].scoreEnd)
                        result[last] = result[last].withEngraving(
                            sectionName: occurrence.name, repeatStart: result[last].repeatStart,
                            repeatCount: result[last].repeatCount, repeatEndCount: count,
                            foldedIntoRepeat: false, scoreEnd: result[last].scoreEnd)
                        rangeStart = nil
                        lastNumberedMeasure = nil
                    }
                }
                if let first = rangeStart, let last = lastNumberedMeasure {
                    result[first] = result[first].withEngraving(
                        sectionName: occurrence.name, repeatStart: true, repeatCount: count,
                        repeatEndCount: 0, foldedIntoRepeat: false, scoreEnd: result[first].scoreEnd)
                    result[last] = result[last].withEngraving(
                        sectionName: occurrence.name, repeatStart: result[last].repeatStart,
                        repeatCount: result[last].repeatCount, repeatEndCount: count,
                        foldedIntoRepeat: false, scoreEnd: result[last].scoreEnd)
                }
            }
            occurrenceIndex = next
        }

        if occurrences.count >= 4 {
            var i = 0
            while i + 3 < occurrences.count {
                let first = occurrences[i]
                var bodyOccurrences = [first]
                var endings: [(occurrence: (name: String, stanza: Int?, range: Range<Int>), number: Int)] = []
                var cursor = i + 1
                while cursor < occurrences.count {
                    let ending = occurrences[cursor]
                    guard !endings.contains(where: { $0.occurrence.name == ending.name }),
                        qualifiesVoltaEnding(ending, body: first) else { break }
                    guard cursor + 1 < occurrences.count else {
                        endings.append((ending, endings.count + 1))
                        cursor += 1
                        break
                    }
                    let repeatedBody = occurrences[cursor + 1]
                    if repeatedBody.name != first.name {
                        endings.append((ending, endings.count + 1))
                        cursor += 1
                        break
                    }
                    guard repeatedBody.name == first.name,
                        engravingEquivalent(measures, first.range, repeatedBody.range),
                        crossTrackEquivalent(first.range, repeatedBody.range) else { break }
                    endings.append((ending, endings.count + 1))
                    bodyOccurrences.append(repeatedBody)
                    cursor += 2
                }
                guard endings.count >= 2 else {
                    i += 1
                    continue
                }
                for repeated in bodyOccurrences.dropFirst() {
                    mergeLyrics(from: repeated, into: first, result: &result)
                    for m in repeated.range {
                        result[m] = result[m].withEngraving(sectionName: repeated.name,
                            repeatStart: false, repeatCount: 0, repeatEndCount: 0,
                            foldedIntoRepeat: true, scoreEnd: result[m].scoreEnd)
                    }
                }
                let bodyLast = first.range.upperBound - 1
                result[first.range.lowerBound] = result[first.range.lowerBound].withEngraving(
                    sectionName: first.name, repeatStart: true, repeatCount: endings.count,
                    repeatEndCount: 0, foldedIntoRepeat: false,
                    scoreEnd: result[first.range.lowerBound].scoreEnd)
                result[bodyLast] = result[bodyLast].withEngraving(
                    sectionName: first.name, repeatStart: result[bodyLast].repeatStart,
                    repeatCount: result[bodyLast].repeatCount, repeatEndCount: 0,
                    foldedIntoRepeat: false, scoreEnd: result[bodyLast].scoreEnd)
                for ending in endings {
                    markVolta(ending.occurrence.range, number: ending.number, result: &result)
                }
                i = cursor
            }
        }
        if occurrences.count >= 4 {
            for i in 0..<(occurrences.count - 3) {
                let first = occurrences[i], second = occurrences[i + 1]
                let repeatedFirst = occurrences[i + 2], repeatedSecond = occurrences[i + 3]
                guard first.name != second.name,
                    first.name == repeatedFirst.name, second.name == repeatedSecond.name,
                    let firstStanza = first.stanza, let repeatedFirstStanza = repeatedFirst.stanza,
                    firstStanza != repeatedFirstStanza,
                    !qualifiesVoltaEnding(second, body: first),
                    engravingEquivalent(measures, first.range, repeatedFirst.range),
                    engravingEquivalent(measures, second.range, repeatedSecond.range),
                    crossTrackEquivalent(first.range, repeatedFirst.range),
                    crossTrackEquivalent(second.range, repeatedSecond.range) else { continue }
                mergeLyrics(from: repeatedFirst, into: first, result: &result)
                mergeLyrics(from: repeatedSecond, into: second, result: &result)
                for m in repeatedFirst.range {
                    result[m] = result[m].withEngraving(sectionName: repeatedFirst.name,
                        repeatStart: false, repeatCount: 0, repeatEndCount: 0,
                        foldedIntoRepeat: true, scoreEnd: result[m].scoreEnd)
                }
                for m in repeatedSecond.range {
                    result[m] = result[m].withEngraving(sectionName: repeatedSecond.name,
                        repeatStart: false, repeatCount: 0, repeatEndCount: 0,
                        foldedIntoRepeat: true, scoreEnd: result[m].scoreEnd)
                }
                result[first.range.lowerBound] = result[first.range.lowerBound].withEngraving(
                    sectionName: first.name, repeatStart: true, repeatCount: 2,
                    repeatEndCount: 0, foldedIntoRepeat: false, scoreEnd: result[first.range.lowerBound].scoreEnd)
                let last = second.range.upperBound - 1
                result[last] = result[last].withEngraving(
                    sectionName: second.name, repeatStart: result[last].repeatStart,
                    repeatCount: result[last].repeatCount, repeatEndCount: 2,
                    foldedIntoRepeat: false, scoreEnd: result[last].scoreEnd)
            }
        }
        return result
    }

    private static func mergeLyrics(
        from source: (name: String, stanza: Int?, range: Range<Int>),
        into target: (name: String, stanza: Int?, range: Range<Int>),
        result: inout [Measure]
    ) {
        for offset in 0..<min(source.range.count, target.range.count) {
            let sourceMeasure = result[source.range.lowerBound + offset]
            let targetIndex = target.range.lowerBound + offset
            let targetMeasure = result[targetIndex]
            let events = zip(targetMeasure.events, sourceMeasure.events).map { lhs, rhs in
                MeasureEvent(startOffset: lhs.startOffset, duration: lhs.duration, content: lhs.content,
                    tieStart: lhs.tieStart, tieStop: lhs.tieStop, state: lhs.state, lyric: lhs.lyric,
                    isLyricMelisma: lhs.isLyricMelisma,
                    stanzaLyrics: lhs.stanzaLyrics.merging(rhs.stanzaLyrics.reduce(into: [:]) { map, item in
                        map[source.stanza ?? item.key] = item.value
                    }) { first, _ in first },
                    hasBreathMark: lhs.hasBreathMark)
            }
            result[targetIndex] = targetMeasure.withEngraving(sectionName: targetMeasure.sectionName,
                repeatStart: targetMeasure.repeatStart, repeatCount: targetMeasure.repeatCount,
                repeatEndCount: targetMeasure.repeatEndCount, foldedIntoRepeat: targetMeasure.foldedIntoRepeat,
                scoreEnd: targetMeasure.scoreEnd, sectionEnd: targetMeasure.sectionEnd,
                voltaStartNumber: targetMeasure.voltaStartNumber,
                voltaEndNumber: targetMeasure.voltaEndNumber)
            result[targetIndex] = Measure(index: targetMeasure.index, startTime: targetMeasure.startTime,
                nominalDuration: targetMeasure.nominalDuration, timeSignature: targetMeasure.timeSignature,
                tempo: targetMeasure.tempo, keyOffset: targetMeasure.keyOffset,
                declaredKey: targetMeasure.declaredKey, events: events,
                directives: targetMeasure.directives, sectionName: targetMeasure.sectionName,
                repeatStart: targetMeasure.repeatStart, repeatCount: targetMeasure.repeatCount,
                repeatEndCount: targetMeasure.repeatEndCount, foldedIntoRepeat: targetMeasure.foldedIntoRepeat,
                isPickup: targetMeasure.isPickup,
                scoreEnd: targetMeasure.scoreEnd, sectionEnd: targetMeasure.sectionEnd,
                voltaStartNumber: targetMeasure.voltaStartNumber,
                voltaEndNumber: targetMeasure.voltaEndNumber)
        }
    }

    private static func markVolta(_ range: Range<Int>, number: Int, result: inout [Measure]) {
        guard let first = range.first, let last = range.last else { return }
        result[first] = result[first].withEngraving(sectionName: result[first].sectionName,
            repeatStart: result[first].repeatStart, repeatCount: result[first].repeatCount,
            repeatEndCount: result[first].repeatEndCount, foldedIntoRepeat: result[first].foldedIntoRepeat,
            scoreEnd: result[first].scoreEnd, voltaStartNumber: number,
            voltaEndNumber: first == last ? number : result[first].voltaEndNumber)
        if last != first {
            result[last] = result[last].withEngraving(sectionName: result[last].sectionName,
                repeatStart: result[last].repeatStart, repeatCount: result[last].repeatCount,
                repeatEndCount: result[last].repeatEndCount, foldedIntoRepeat: result[last].foldedIntoRepeat,
                scoreEnd: result[last].scoreEnd, voltaStartNumber: result[last].voltaStartNumber,
                voltaEndNumber: number)
        }
    }

    private static func stanzaCount(for name: String, in sheet: Sheet) -> Int {
        let stanzas = sheet.entries.filter { $0.name == name }.flatMap { entry in
            entry.sections.flatMap { section in section.lyrics.compactMap(\.stanza) }
        }
        return Set(stanzas.filter { $0 > 0 }).count
    }

    private static func isQualifiedVoltaName(_ name: String) -> Bool {
        let lower = name.lowercased()
        return ["ending1", "ending2", "a1", "a2", "e1", "e2", "volta1", "volta2"].contains(lower)
    }

    private static func qualifiesVoltaEnding(
        _ ending: (name: String, stanza: Int?, range: Range<Int>),
        body: (name: String, stanza: Int?, range: Range<Int>)
    ) -> Bool {
        isQualifiedVoltaName(ending.name)
            || (body.range.count >= 2
                && ending.range.count <= body.range.count
                && ending.range.count <= 4)
    }

    private static func engravingEquivalentAcrossTracks(
        _ tracks: [[Measure]], _ lhs: Range<Int>, _ rhs: Range<Int>
    ) -> Bool {
        tracks.allSatisfy { measures in
            measures.count >= max(lhs.upperBound, rhs.upperBound)
                && engravingEquivalent(measures, lhs, rhs)
        }
    }

    private static func engravingEquivalent(
        _ measures: [Measure], _ lhs: Range<Int>, _ rhs: Range<Int>
    ) -> Bool {
        guard lhs.count == rhs.count else { return false }
        for (a, b) in zip(lhs, rhs) {
            let left = measures[a]
            let right = measures[b]
            guard left.nominalDuration == right.nominalDuration,
                left.tempo == right.tempo,
                left.keyOffset == right.keyOffset,
                left.declaredKey == right.declaredKey,
                left.timeSignature == right.timeSignature,
                left.events.count == right.events.count,
                left.directives.map({ String(describing: $0.kind) }) == right.directives.map({ String(describing: $0.kind) })
            else { return false }
            for (x, y) in zip(left.events, right.events) {
                guard x.startOffset == y.startOffset, x.duration == y.duration,
                    x.content == y.content,
                    x.state.tempo == y.state.tempo,
                    x.state.keyOffset == y.state.keyOffset,
                    x.state.declaredKey == y.state.declaredKey,
                    x.state.timeSignature == y.state.timeSignature,
                    x.state.dynamicLevel == y.state.dynamicLevel
                else { return false }
            }
        }
        return true
    }

    /// Builds a unified score-level time signature schedule across all playback sections.
    private static func buildScoreTimeSignatures(
        sheet: Sheet,
        defaultBeat: Beat
    ) -> [(position: Double, beat: Beat)] {
        let orders = sheet.effectivePlaybackOrders
        let globalMin = TmdPlaybackRenderer.globalEarliestPosition(in: sheet)
        let offset = globalMin < 0.0 ? -globalMin : 0.0
        var schedule: [(position: Double, beat: Beat)] = []

        func upsertTimeSignature(at position: Double, beat: Beat) {
            if let idx = schedule.firstIndex(where: { abs($0.position - position) < 1e-4 }) {
                schedule[idx] = (position: position, beat: beat)
            } else {
                schedule.append((position: position, beat: beat))
                schedule.sort { $0.position < $1.position }
            }
        }

        var sectionStart = 0.0
        var currentBeat = defaultBeat

        // If the first section has a negative-start pickup before timelinePosition 0, adopt its initial beat at 0.0
        if offset > 0 {
            for order in orders {
                if case .name(let rawFirstSecName) = order {
                    let firstSecName = Playback.parseSectionSelector(rawFirstSecName).name
                    let matching = sheet.entries.filter {
                        $0.name == firstSecName && !$0.isPrototype && $0.start < 0
                    }
                    if let firstPickup = matching.first {
                        let b = TmdPlaybackRenderer.entryInitialBeat(
                            for: firstPickup, in: sheet, fallback: defaultBeat)
                        upsertTimeSignature(at: 0.0, beat: b)
                        currentBeat = b
                    }
                    break
                }
            }
        }

        for order in orders {
            guard case .name(let rawSecName) = order else { continue }
            let secName = Playback.parseSectionSelector(rawSecName).name
            let secDur = TmdPlaybackRenderer.duration(of: secName, in: sheet, beat: currentBeat)
            let sectionEnd = sectionStart + secDur
            let matching = sheet.entries.filter { $0.name == secName && !$0.isPrototype }
            guard !matching.isEmpty else {
                sectionStart = sectionEnd
                continue
            }

            var paragraphSchedules: [[(position: Double, beat: Beat)]] = []
            var explicitSchedules: [[(position: Double, beat: Beat)]] = []
            var initialCandidates: [Beat] = []
            var trailingBeats: [Beat] = []

            for paragraph in matching {
                let entryBeat = TmdPlaybackRenderer.entryInitialBeat(
                    for: paragraph, in: sheet, fallback: currentBeat)
                if !initialCandidates.contains(entryBeat) {
                    initialCandidates.append(entryBeat)
                }
                let pStart =
                    sectionStart + Double(paragraph.start)
                    * TmdPlaybackRenderer.measureDuration(for: entryBeat)
                let minPos = (paragraph.start < 0 && sectionStart > 0) ? sectionStart : pStart
                var pos = pStart
                var pSchedule: [(position: Double, beat: Beat)] = []
                var hasExplicitInterior = false

                for section in paragraph.sections {
                    let unitDur = 4.0 / Double(max(1, section.noteLength))
                    let totalUnits = section.unitGroups.reduce(0) { $0 + max(0, $1.length) }
                    for dir in section.directives {
                        if case .timeSignature(let b) = dir.kind {
                            let rawPos = pos + Double(max(0, dir.position)) * unitDur
                            let effectivePos = max(rawPos, minPos)
                            let shiftedPos = effectivePos + offset
                            let isTrailing =
                                dir.position >= totalUnits && effectivePos >= sectionEnd - 1e-6
                            if isTrailing {
                                if !trailingBeats.contains(b) {
                                    trailingBeats.append(b)
                                }
                            } else {
                                hasExplicitInterior = true
                                if let idx = pSchedule.firstIndex(where: {
                                    abs($0.position - shiftedPos) < 1e-4
                                }) {
                                    pSchedule[idx] = (position: shiftedPos, beat: b)
                                } else {
                                    pSchedule.append((position: shiftedPos, beat: b))
                                    pSchedule.sort { $0.position < $1.position }
                                }
                            }
                        }
                    }
                    pos += Double(totalUnits) * unitDur
                }

                let startShifted = minPos + offset
                if !pSchedule.contains(where: { abs($0.position - startShifted) < 1e-4 }) {
                    pSchedule.insert((position: startShifted, beat: entryBeat), at: 0)
                }
                paragraphSchedules.append(pSchedule)
                if hasExplicitInterior {
                    explicitSchedules.append(pSchedule)
                }
            }

            func schedulesEqual(
                _ lhs: [(position: Double, beat: Beat)],
                _ rhs: [(position: Double, beat: Beat)]
            ) -> Bool {
                guard lhs.count == rhs.count else { return false }
                for (a, b) in zip(lhs, rhs) {
                    if abs(a.position - b.position) >= 1e-4 || a.beat != b.beat {
                        return false
                    }
                }
                return true
            }

            if !explicitSchedules.isEmpty {
                let firstExplicit = explicitSchedules[0]
                let explicitDisagree = explicitSchedules.dropFirst().contains {
                    !schedulesEqual($0, firstExplicit)
                }
                if explicitDisagree {
                    let chosen = selectConductorBeat(
                        from: initialCandidates, sectionDuration: secDur)
                    upsertTimeSignature(at: sectionStart + offset, beat: chosen)
                    currentBeat = chosen
                } else {
                    for item in firstExplicit {
                        upsertTimeSignature(at: item.position, beat: item.beat)
                        currentBeat = item.beat
                    }
                }
            }

            if !trailingBeats.isEmpty {
                let chosenTrailing = trailingBeats[0]
                upsertTimeSignature(at: sectionEnd + offset, beat: chosenTrailing)
                currentBeat = chosenTrailing
            }

            sectionStart = sectionEnd
        }

        return schedule
    }

    /// Selects the common conductor time signature when multiple distinct meters occur simultaneously.
    private static func selectConductorBeat(
        from candidates: [Beat],
        sectionDuration: Double
    ) -> Beat {
        guard let first = candidates.first else {
            return Beat(count: 4, noteValue: 4)
        }
        guard candidates.count > 1 else {
            return first
        }
        let divisible = candidates.filter { b in
            let dur = TmdPlaybackRenderer.measureDuration(for: b)
            guard dur > 1e-6 && sectionDuration > 1e-4 else { return false }
            let bars = sectionDuration / dur
            return abs(bars.rounded() - bars) < 1e-3 && bars.rounded() >= 1.0
        }
        let pool = divisible.isEmpty ? candidates : divisible

        func rank(_ b: Beat) -> (Int, Double, Double) {
            let tier: Int
            if b.noteValue == 4 && (2...6).contains(b.count) {
                tier = 0
            } else if b.noteValue == 8 && (3...12).contains(b.count) {
                tier = 1
            } else if b.noteValue == 2 && (2...4).contains(b.count) {
                tier = 2
            } else {
                tier = 3
            }
            let dur = TmdPlaybackRenderer.measureDuration(for: b)
            return (tier, abs(dur - 4.0), -dur)
        }

        return pool.min { rank($0) < rank($1) } ?? first
    }
}
