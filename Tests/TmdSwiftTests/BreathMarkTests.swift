import Foundation
import Testing
import TmdABC
import TmdBraille
import TmdChordPro
import TmdLSP
import TmdLilyPond
import TmdMIDI
import TmdMusicXML
import TmdReaper
import TmdUTAU
import TmdVocaloid

@testable import TmdSwift

@Suite("Breath Mark ({v}) Tests")
struct BreathMarkTests {

    // MARK: - 1. Lexer & Parser

    @Test func testParseBasicBreathMarkInMeasure() throws {
        let tmd = """
            ::SCORE::
            ** Breath Basic **
            != 120
            ?= C
            <4/4>

            A:Vocal@|0|{
                <4*>
                | 1 2 {v} 3 4 |
            }
            -> A ->#
            """
        let sheet = try TmdParser.parseThrowing(string: tmd)
        let section = try #require(sheet.entries.first?.sections.first)
        #expect(section.unitGroups.count == 4)
        #expect(section.directives == [SectionDirective(position: 2, kind: .breathMark)])
    }

    @Test func testParseCompactDigitAdjacency() throws {
        let tmd = """
            ::SCORE::
            ** Compact Digits **
            != 120
            ?= C
            <4/4>

            A:Vocal@|0|{
                <4*>
                | 12{v}34 |
            }
            -> A ->#
            """
        let sheet = try TmdParser.parseThrowing(string: tmd)
        let section = try #require(sheet.entries.first?.sections.first)
        #expect(section.unitGroups.count == 4)
        #expect(section.directives == [SectionDirective(position: 2, kind: .breathMark)])
    }

    @Test func testParseBreathMarkInsideUnitGroup() throws {
        let tmd = """
            ::SCORE::
            ** UnitGroup Breath **
            != 120
            ?= C
            <4/4>

            A:Vocal@|0|{
                <4*>
                | (1 2 {v} 3 4) 5 6 7 |
            }
            -> A ->#
            """
        let sheet = try TmdParser.parseThrowing(string: tmd)
        let section = try #require(sheet.entries.first?.sections.first)
        #expect(section.unitGroups.count == 4)
        let firstGroup = try #require(section.unitGroups.first)
        #expect(firstGroup.units.count == 4)
        #expect(firstGroup.breathPositions == [2])
    }

    @Test func testParseRejectsUppercaseAndInnerWhitespace() {
        let invalidCases = [
            "| 1 2 {V} 3 4 |",
            "| 1 2 { v } 3 4 |",
            "| 1 2 {v } 3 4 |",
            "| 1 2 { v} 3 4 |",
        ]
        for measure in invalidCases {
            let tmd = """
                ::SCORE::
                ** Invalid Breath **
                != 120
                ?= C
                <4/4>

                A:Vocal@|0|{
                    <4*>
                    \(measure)
                }
                -> A ->#
                """
            #expect(throws: Error.self) {
                _ = try TmdParser.parseThrowing(string: tmd)
            }
        }
    }

    @Test func testParseRejectsBreathMarkInHeaderAndPlaybackFlow() {
        let inHeader = """
            ::SCORE::
            ** Header Breath **
            {v}
            != 120
            ?= C
            <4/4>

            A:Vocal@|0|{
                <4*>
                | 1 2 3 4 |
            }
            -> A ->#
            """
        #expect(throws: Error.self) {
            _ = try TmdParser.parseThrowing(string: inHeader)
        }

        let inPlayback = """
            ::SCORE::
            ** Playback Breath **
            != 120
            ?= C
            <4/4>

            A:Vocal@|0|{
                <4*>
                | 1 2 3 4 |
            }
            -> A -> {v} ->#
            """
        #expect(throws: Error.self) {
            _ = try TmdParser.parseThrowing(string: inPlayback)
        }
    }

    @Test func testBreathMarkPreservedThroughMacroExpansionAndTransposition() throws {
        let tmd = """
            ::SCORE::
            ** Macro Breath **
            != 120
            ?= C
            <4/4>

            Theme {
                <4*>
                | 1 2 {v} 3 4 |
            }
            -> (play (transpose Theme 2) Vocal) ->#
            """
        let sheet = try TmdParser.parseThrowing(string: tmd)
        let expanded = try TmdMacroEvaluator.expandThrowing(sheet)
        let vocalEntry = try #require(expanded.entries.first { $0.assignment == "Vocal" })
        let section = try #require(vocalEntry.sections.first)
        #expect(section.directives == [SectionDirective(position: 2, kind: .breathMark)])
        // Verify notes were transposed while breath mark stayed intact
        if case .note(let firstNote) = section.unitGroups[0].units[0] {
            #expect(firstNote.degree == .d)
        } else {
            Issue.record("Expected transposed note D (degree 2)")
        }
    }

    @Test func testBreathMarkDoesNotConsumeLyricSlots() throws {
        let tmd = """
            ::SCORE::
            ** Lyric Slot Alignment **
            != 120
            ?= C
            <4/4>

            A:Vocal@|0|{
                <4*>
                | 1 2 {v} 3 4 |
                L| a b c d |
            }
            -> A ->#
            """
        let diags = TmdScoreValidator.validate(source: tmd)
        #expect(diags.isEmpty, "Expected no diagnostics, got: \(diags)")
    }

    // MARK: - 2. Playback Timeline & MIDI Invariance

    @Test func testPlaybackTimelineAndMIDIAreUnaffectedByBreathMarks() throws {
        let withoutBreath = """
            ::SCORE::
            ** Timing Invariance **
            != 120
            ?= C
            <4/4>

            A:Piano@|0|{
                <4*>
                | 1 2 3 4 | 5 6 7 1^ |
            }
            -> A ->#
            """
        let withBreath = """
            ::SCORE::
            ** Timing Invariance **
            != 120
            ?= C
            <4/4>

            A:Piano@|0|{
                <4*>
                | 1 2 {v} 3 4 | {v} 5 (6 {v} 7) 1^ 2^ |
            }
            -> A ->#
            """
        let sheetNo = try TmdParser.parseThrowing(string: withoutBreath)
        let sheetYes = try TmdParser.parseThrowing(string: withBreath)

        let tlNo = TmdPlaybackRenderer.render(sheet: sheetNo, instrument: "Piano")
        let tlYes = TmdPlaybackRenderer.render(sheet: sheetYes, instrument: "Piano")

        #expect(tlNo.duration == tlYes.duration)
        #expect(tlNo.events.count == 8)
        // Only the 2nd beat of bar 2 differs because (6 7) is a tuplet vs 6 7, so compare identical rhythm below
        let withBreathSameRhythm = """
            ::SCORE::
            ** Timing Invariance **
            != 120
            ?= C
            <4/4>

            A:Piano@|0|{
                <4*>
                | 1 2 {v} 3 4 | {v} 5 6 7 1^ |
            }
            -> A ->#
            """
        let sheetSame = try TmdParser.parseThrowing(string: withBreathSameRhythm)
        let tlSame = TmdPlaybackRenderer.render(sheet: sheetSame, instrument: "Piano")
        #expect(tlNo.duration == tlSame.duration)
        #expect(tlNo.events == tlSame.events)

        // MIDI bytes must be byte-for-byte identical
        let midiNo = try TmdMIDIGenerator.generateMIDI(from: sheetNo)
        let midiSame = try TmdMIDIGenerator.generateMIDI(from: sheetSame)
        #expect(midiNo == midiSame)

        // Directive lane carries breath marks at 2.0 and 4.0
        let breathPositions = tlSame.directives
            .filter { $0.kind == .breathMark }
            .map(\.position)
        #expect(breathPositions == [2.0, 4.0])

        // Inside UnitGroup breath mark is at 5.5 (beat 5.0 + half of beat 1.0)
        let unitGroupBreaths = tlYes.directives
            .filter { $0.kind == .breathMark }
            .map(\.position)
        #expect(unitGroupBreaths == [2.0, 4.0, 5.5])
    }

    // MARK: - 3. Validator Stage 8 Diagnostics

    @Test func testValidatorValidPlacementsProduceNoWarnings() {
        let tmd = """
            ::SCORE::
            ** Valid Breaths **
            != 120
            ?= C
            <4/4>

            A:Vocal@|0|{
                <4*>
                | 1 2 {v} 3 4 | {v} 1 - {v} 2+4 {v} 3 |
            }
            -> A ->#
            """
        let diags = TmdScoreValidator.validate(source: tmd)
        #expect(diags.isEmpty, "Expected no diagnostics, got: \(diags)")
    }

    @Test func testValidatorWarnsOnRedundantBreath() {
        let tmd = """
            ::SCORE::
            ** Redundant Breath **
            != 120
            ?= C
            <4/4>

            A:Vocal@|0|{
                <4*>
                | 1 {v} {v} 2 {v} {mf} {v} 3 4 {v} | {v} 1 2 3 4 |
            }
            -> A ->#
            """
        let diags = TmdScoreValidator.validate(source: tmd)
        let redundant = diags.filter { $0.rule == .redundantBreath && $0.severity == .warning }
        #expect(redundant.count == 3, "Expected 3 W-REDUNDANT-BREATH warnings, got \(redundant)")
    }

    @Test func testValidatorWarnsOnNoPrecedingNote() {
        let tmd = """
            ::SCORE::
            ** No Preceding Note **
            != 120
            ?= C
            <4/4>

            A:Vocal@|0|{
                <4*>
                | {v} 1 0 {v} 2 3 |
            }
            A:CHORD@|0|{
                <4*>
                | [C] {v} - [G] - |
            }
            A:Drums@|0|{
                <4*>
                | X {v} x S x |
            }
            -> A ->#
            """
        let diags = TmdScoreValidator.validate(source: tmd)
        let noNote = diags.filter { $0.rule == .breathNoPrecedingNote && $0.severity == .warning }
        #expect(noNote.count == 4, "Expected 4 W-BREATH-NO-PRECEDING-NOTE warnings, got \(noNote)")
    }

    @Test func testValidatorWarnsOnBreathInTieAndPreservesTie() throws {
        let tmd = """
            ::SCORE::
            ** Breath In Tie **
            != 120
            ?= C
            <4/4>

            A:Vocal@|0|{
                <4*>
                | 1 {v} - 2 3 |
            }
            -> A ->#
            """
        let diags = TmdScoreValidator.validate(source: tmd)
        #expect(diags.contains { $0.rule == .breathInTie && $0.severity == .warning })

        let sheet = try TmdParser.parseThrowing(string: tmd)
        let tl = TmdPlaybackRenderer.render(sheet: sheet, instrument: "Vocal")
        // Tie remains unbroken: note 1 has duration 2.0
        #expect(tl.events.first?.duration == 2.0)
    }

    @Test func testValidatorRejectsBreathMarkInLyricLine() {
        let tmd = """
            ::SCORE::
            ** Lyric Breath **
            != 120
            ?= C
            <4/4>

            A:Vocal@|0|{
                <4*>
                | 1 2 3 4 |
                L| a {v} b c d |
            }
            -> A ->#
            """
        let diags = TmdScoreValidator.validate(source: tmd)
        #expect(diags.contains { $0.rule == .lyricDirective && $0.severity == .error })
    }

    // MARK: - 4. Formatter

    @Test func testFormatterNormalizesSpacingAndCollapsesDuplicates() {
        let raw = """
            ::SCORE::
            ** Format Breath **
            != 120
            ?= C
            <4/4>

            A:Vocal@|0|{
                <4*>
                12{v}{v}34 | {v} (1 2 {v} {v} 3 4) {v} {mf} {v} 5 6 7
            }
            -> A ->#
            """
        let formatted = TmdRefactor.format(raw)
        #expect(formatted.contains("| 1 2 {v} 3 4 | {v} (1 2 {v} 3 4) {v} {mf} 5 6 7 |"))
        // Idempotency
        #expect(TmdRefactor.format(formatted) == formatted)
    }

    @Test func testASTSheetFormatCollapsesBreathAcrossUnitGroupBoundaryAndDirectives() throws {
        let tmd = """
            ::SCORE::
            ** AST Format Breath **
            != 120
            ?= C
            <4/4>

            A:Vocal@|0|{
                <4*>
                | 1 {v} ({v} 2 3) {v} {mf} {v} 4 5 |
            }
            -> A ->#
            """
        let sheet = try TmdParser.parseThrowing(string: tmd)
        let formatted = sheet.format()
        #expect(formatted.contains("| 1 {v} (2 3)%(-) {v} {mf} 4 5 |"))
        #expect(!formatted.contains("{v} ({v}"))
        #expect(!formatted.contains("{v} {mf} {v}"))
    }

    // MARK: - 5. Notation Exporters (MusicXML, ABC, LilyPond) & Others

    @Test func testMusicXMLExportsBreathMarkCorrectly() throws {
        let tmd = """
            ::SCORE::
            ** MusicXML Breath **
            != 120
            ?= C
            <4/4>

            A:Vocal@|0|{
                <4*>
                | {v} 1 2 {v} {v} 0 {v} 3+5 {v} | {v} 1 2 3 4 |
            }
            -> A ->#
            """
        let sheet = try TmdParser.parseThrowing(string: tmd)
        let xml = TmdMusicXMLGenerator.generateMusicXML(from: sheet)

        // Expected breath marks:
        // 1. `{v}` at start -> ignored
        // 2. `2 {v} {v}` -> 1 breath mark on D4
        // 3. `0 {v}` -> ignored (after rest)
        // 4. `3+5 {v} | {v}` -> collapsed into 1 breath mark on E4/G4 dyad (primary note only)
        let breathCount = xml.components(separatedBy: "<breath-mark/>").count - 1
        #expect(breathCount == 2, "Expected exactly 2 <breath-mark/> elements, got \(breathCount)")
        #expect(xml.contains("<notations>\n            <articulations>\n              <breath-mark/>\n            </articulations>\n          </notations>"))
        // Must not force breath-mark-value attribute
        #expect(!xml.contains("breath-mark-value"))
    }

    @Test func testMusicXMLCrossBarlineBreathAttachesToPreviousMeasure() throws {
        let tmd = """
            ::SCORE::
            ** Cross Barline **
            != 120
            ?= C
            <4/4>

            A:Vocal@|0|{
                <4*>
                | 1 2 3 4 | {v} 5 6 7 1^ |
            }
            -> A ->#
            """
        let sheet = try TmdParser.parseThrowing(string: tmd)
        let xml = TmdMusicXMLGenerator.generateMusicXML(from: sheet)
        let breathCount = xml.components(separatedBy: "<breath-mark/>").count - 1
        #expect(breathCount == 1)
        // Must appear in measure 1, before measure 2
        let m1Range = try #require(xml.range(of: "<measure number=\"1\">"))
        let m2Range = try #require(xml.range(of: "<measure number=\"2\">"))
        let breathRange = try #require(xml.range(of: "<breath-mark/>"))
        #expect(breathRange.lowerBound > m1Range.upperBound && breathRange.upperBound < m2Range.lowerBound)
    }

    @Test func testABCExportsBreathMarkBeforePrecedingNote() throws {
        let tmd = """
            ::SCORE::
            ** ABC Breath **
            != 120
            ?= C
            <4/4>

            A:Vocal@|0|{
                <4*>
                | {v} 1 2 {v} {v} 0 {v} 3+5 | {v} 1 2 3 4 |
            }
            -> A ->#
            """
        let sheet = try TmdParser.parseThrowing(string: tmd)
        let abc = TmdABCGenerator.generateABC(from: sheet)

        let breathCount = abc.components(separatedBy: "!breath!").count - 1
        #expect(breathCount == 2, "Expected 2 !breath! decorations in ABC, got \(breathCount):\n\(abc)")
        #expect(abc.contains("!breath!D4"))
        #expect(abc.contains("!breath![EG]4"))
    }

    @Test func testLilyPondExportsBreathMarkAfterPrecedingNote() throws {
        let tmd = """
            ::SCORE::
            ** LilyPond Breath **
            != 120
            ?= C
            <4/4>

            A:Vocal@|0|{
                <4*>
                | {v} 1 2 {v} {v} 0 {v} 3+5 | {v} 1 2 3 4 |
            }
            -> A ->#
            """
        let sheet = try TmdParser.parseThrowing(string: tmd)
        let ly = TmdLilyPondGenerator.generateLilyPond(from: sheet)

        let breathCount = ly.components(separatedBy: "\\breathe").count - 1
        #expect(breathCount == 2, "Expected 2 \\breathe commands in LilyPond, got \(breathCount):\n\(ly)")
        #expect(ly.contains("d'4 \\breathe"))
        #expect(ly.contains("<e' g'>4 \\breathe"))
    }

    @Test func testOtherExportersIgnoreBreathMarkCleanly() throws {
        let tmd = """
            ::SCORE::
            ** Other Exporters **
            != 120
            ?= C
            <4/4>

            A:Vocal@|0|{
                <4*>
                | 1 2 {v} 3 4 |
                L| a b c d |
            }
            A:CHORD@|0|{
                <4*>
                | [C] - [G] - |
            }
            -> A ->#
            """
        let sheet = try TmdParser.parseThrowing(string: tmd)
        #expect(try !TmdReaperGenerator.generateRPP(from: sheet).isEmpty)
        #expect(!TmdChordProGenerator.generateChordPro(from: sheet).isEmpty)
        #expect(!TmdBrailleGenerator.generateBraille(from: sheet).isEmpty)
        #expect(!TmdVSQGenerator.generateVSQ(from: sheet).isEmpty)
        #expect(!TmdVSQXGenerator.generateVSQX(from: sheet).isEmpty)
        #expect(!TmdUSTGenerator.generateUST(from: sheet).isEmpty)
    }

    // MARK: - 6. LSP Auto-Completion

    @Test func testLSPCompletionOffersBreathMarkInMeasureAndExclusivelyInUnitGroup() {
        let source = """
            ::SCORE::
            ** LSP Breath **
            != 120
            ?= C
            <4/4>

            A:Vocal@|0|{
                <4*>
                | 1 2 {
                | (1 2 {
            }
            -> A ->#
            """
        // Line 8: "    | 1 2 {" (col 11)
        let measureItems = TmdLSPCompletionEngine.complete(
            source: source, position: TmdLSPPosition(line: 8, character: 11))
        #expect(measureItems.contains { $0.label == "v" && $0.insertText == "v}" })
        #expect(measureItems.count > 1)

        // Line 9: "    | (1 2 {" (col 12) — inside UnitGroup, ONLY breath mark is valid
        let groupItems = TmdLSPCompletionEngine.complete(
            source: source, position: TmdLSPPosition(line: 9, character: 12))
        #expect(groupItems.count == 1)
        #expect(groupItems.first?.label == "v")
        #expect(groupItems.first?.insertText == "v}")
    }

    @Test func testLSPCompletionExcludesLyricLinesAndHandlesCompactUnitGroupBrace() {
        let source = """
            ::SCORE::
            ** LSP Edge Cases **
            != 120
            ?= C
            <4/4>

            A:Vocal@|0|{
                <4*>
                | ({
                | (1{
                L| a {
                L1| a {
            }
            -> A ->#
            """
        // Line 8: "    | ({" (col 8) — inside UnitGroup with no space, ONLY breath mark
        let openGroupItems = TmdLSPCompletionEngine.complete(
            source: source, position: TmdLSPPosition(line: 8, character: 8))
        #expect(openGroupItems.count == 1)
        #expect(openGroupItems.first?.label == "v")

        // Line 9: "    | (1{" (col 9) — inside UnitGroup adjacent to digit, ONLY breath mark
        let digitGroupItems = TmdLSPCompletionEngine.complete(
            source: source, position: TmdLSPPosition(line: 9, character: 9))
        #expect(digitGroupItems.count == 1)
        #expect(digitGroupItems.first?.label == "v")

        // Line 10: "    L| a {" (col 10) — lyric line must return []
        let lyricItems = TmdLSPCompletionEngine.complete(
            source: source, position: TmdLSPPosition(line: 10, character: 10))
        #expect(lyricItems.isEmpty)

        // Line 11: "    L1| a {" (col 11) — numbered stanza lyric line must return []
        let stanzaLyricItems = TmdLSPCompletionEngine.complete(
            source: source, position: TmdLSPPosition(line: 11, character: 11))
        #expect(stanzaLyricItems.isEmpty)
    }
}

extension BreathMarkTests {
    @Test(arguments: ["{ v }", "{v }", "{ v}"])
    func testFormatterPreservesInvalidBreathSpacing(invalid: String) {
        let source = """
            ::SCORE::
            A:Vocal@|{
                <4*>
                | 1 \(invalid) {v} 2 3 4 |
                | (1 \(invalid) {v} 2) 3 4 5 |
            }
            -> A ->#
            """
        let formatted = TmdRefactor.format(source)
        #expect(formatted.contains("| 1 \(invalid) {v} 2 3 4 |"))
        #expect(formatted.contains("(1 \(invalid) {v} 2)"))
        #expect(TmdRefactor.format(formatted) == formatted)
    }

    @Test func testValidatorPointsAtEachOffendingBreathMark() {
        let source = """
            ::SCORE::
            != 120
            ?= C
            <4/4>
            A:Vocal@|{
                <4*>
                /* {v} */
                | 1 {v} 0 {v} (2 {v} {v} -) 3 |
            }
            -> A ->#
            """
        let diagnostics = TmdScoreValidator.validate(source: source)
        let bounds: [(TmdDiagnosticRule, Int)] = [
            (.breathNoPrecedingNote, 15), (.breathInTie, 22), (.redundantBreath, 26),
        ]
        for (rule, column) in bounds {
            let matches = diagnostics.filter { $0.rule == rule }
            #expect(matches.count == 1)
            #expect(matches.first?.line == 8)
            #expect(matches.first?.column == column)
            #expect(matches.first?.endColumn == column + 3)
        }
    }

    @Test(arguments: [("/*", "*/"), ("\"\"\"", "\"\"\"")])
    func testLSPExcludesOpaqueBlocks(delimiters: (String, String)) {
        let (open, close) = delimiters
        let source = """
            ::SCORE::
            A:Vocal@|{
                <4*>
                \(open)
                | 1 2 {
                \(close)
                | 1 2 {
            }
            """
        #expect(
            TmdLSPCompletionEngine.complete(
                source: source, position: .init(line: 4, character: 11)
            ).isEmpty)
        #expect(
            TmdLSPCompletionEngine.complete(
                source: source, position: .init(line: 6, character: 11)
            ).contains { $0.label == "v" })
    }

    @Test func testBreathAtParagraphBoundaryIsPromotedOnce() throws {
        let source = """
            ::SCORE::
            != 120
            ?= C
            <4/4>
            A:Vocal@|{
                <4*>
                | 1 2 3 4 {v} |
            }
            B:Vocal@|{
                <4*>
                | {v} 5 6 7 1^ |
            }
            -> A -> B ->#
            """
        let sheet = try TmdParser.parseThrowing(string: source)
        let timeline = TmdPlaybackRenderer.render(sheet: sheet, instrument: "Vocal")
        #expect(timeline.directives.filter { $0.kind == .breathMark }.map(\.position) == [4])
        let measures = TmdMeasureRenderer.renderMeasures(sheet: sheet, instrument: "Vocal")
        #expect(measures.first?.events.last?.hasBreathMark == true)
        #expect(measures.flatMap(\.directives).allSatisfy { $0.kind != .breathMark })
    }
}
