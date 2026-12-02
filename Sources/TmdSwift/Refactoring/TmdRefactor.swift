import Foundation

/// Errors that can occur during TMD refactoring operations.
public enum TmdRefactorError: Error, LocalizedError, Equatable {
    case invalidScore(String)
    case instrumentNotFound(String)
    case sectionNotFound(String)
    case trackNotFound(String)
    case invalidOperation(String)

    public var errorDescription: String? {
        switch self {
        case .invalidScore(let reason):
            return "Invalid score: \(reason)"
        case .instrumentNotFound(let inst):
            return "Instrument '\(inst)' not found in score"
        case .sectionNotFound(let sec):
            return "Section '\(sec)' not found in score"
        case .trackNotFound(let track):
            return "Track '\(track)' not found in score"
        case .invalidOperation(let op):
            return op
        }
    }
}

/// Target selector for scoped refactoring operations.
public struct TmdRefactorTarget: Sendable, Equatable {
    public var section: String?
    public var instrument: String?

    public init(section: String? = nil, instrument: String? = nil) {
        self.section = section
        self.instrument = instrument
    }

    /// Resolves an optional target selector when at least one of `section` or `instrument` is non-nil.
    public static func resolve(section: String?, instrument: String?) -> TmdRefactorTarget? {
        guard section != nil || instrument != nil else { return nil }
        return TmdRefactorTarget(section: section, instrument: instrument)
    }

    /// Returns whether the given section and instrument match this target selector.
    public func matches(section: String, instrument: String) -> Bool {
        (self.section == nil || self.section == section)
            && (self.instrument == nil || self.instrument == instrument)
    }
}

/// Provides source-preserving formatting and refactoring operations on TMD score documents.
public struct TmdRefactor {

    private static let paragraphHeaderRegex = try! NSRegularExpression(
        pattern:
            "^([a-zA-Z0-9_\\-\\u4e00-\\u9fa5]+)\\s*:\\s*([a-zA-Z0-9_\\-\\u4e00-\\u9fa5]+)(?:\\s*\\[[^\\]]*\\])?\\s*(@[^{]*)?\\s*\\{",
        options: []
    )

    private static let gridSubdivisionRegex = try! NSRegularExpression(
        pattern: "^<(\\d+)\\*>",
        options: []
    )

    /// Parses a paragraph header line (`<section>:<instrument>@... {`) and returns `(section, instrument)` if matched.
    static func parseParagraphHeaderLine(_ trimmedLine: String) -> (
        section: String, instrument: String
    )? {
        let nsTrimmed = trimmedLine as NSString
        let range = NSRange(location: 0, length: nsTrimmed.length)
        guard
            let match = paragraphHeaderRegex.firstMatch(in: trimmedLine, options: [], range: range)
        else {
            return nil
        }
        return (
            section: nsTrimmed.substring(with: match.range(at: 1)),
            instrument: nsTrimmed.substring(with: match.range(at: 2))
        )
    }

    /// Parses a grid subdivision marker line (`<N*>`) and returns `N` if matched.
    static func parseGridSubdivisionLine(_ trimmedLine: String) -> Int? {
        let nsTrimmed = trimmedLine as NSString
        let range = NSRange(location: 0, length: nsTrimmed.length)
        guard
            let match = gridSubdivisionRegex.firstMatch(in: trimmedLine, options: [], range: range)
        else {
            return nil
        }
        return Int(nsTrimmed.substring(with: match.range(at: 1))) ?? 4
    }

    /// Formats a TMD source string preserving comments and line layout while normalizing whitespace and bar tokens.
    public static func format(_ source: String) -> String {
        var resultLines: [String] = []
        let rawLines = source.components(separatedBy: .newlines)
        var inProgramBlock = false
        var inPlaybackFlow = false
        var justClosedEntry = false
        var indentLevel = 0
        var activeGridSize: Int?
        var hasBreathSinceLastUnit = false
        var i = 0

        while i < rawLines.count {
            let line = rawLines[i]
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            if trimmed.contains("\"\"\"") {
                let occurrences = trimmed.components(separatedBy: "\"\"\"").count - 1
                if occurrences % 2 != 0 {
                    inProgramBlock.toggle()
                }
                resultLines.append(line)
                i += 1
                continue
            }

            if inProgramBlock {
                resultLines.append(line)
                i += 1
                continue
            }

            if trimmed.isEmpty {
                if indentLevel > 0,
                    let last = resultLines.last,
                    last.trimmingCharacters(in: .whitespaces).hasSuffix("{")
                {
                    i += 1
                    continue
                }
                resultLines.append("")
                justClosedEntry = false
                i += 1
                continue
            }

            if trimmed == "}" {
                while resultLines.last?.trimmingCharacters(in: .whitespaces).isEmpty == true {
                    resultLines.removeLast()
                }
                indentLevel = max(0, indentLevel - 1)
                resultLines.append(formatLine(line, indent: indentLevel))
                if indentLevel == 0 {
                    justClosedEntry = true
                    activeGridSize = nil
                    hasBreathSinceLastUnit = false
                }
                inPlaybackFlow = false
                i += 1
                continue
            }

            if indentLevel == 0 && justClosedEntry {
                if resultLines.last?.trimmingCharacters(in: .whitespaces).isEmpty == false {
                    resultLines.append("")
                }
                justClosedEntry = false
            }

            // If line starts a standalone or multi-line block comment
            if trimmed.hasPrefix("/*")
                && (!trimmed.contains("*/") || stripInlineComment(from: trimmed).isEmpty)
            {
                var commentLines = [line]
                if !trimmed.contains("*/") || trimmed == "/*" {
                    var j = i + 1
                    while j < rawLines.count {
                        commentLines.append(rawLines[j])
                        if rawLines[j].contains("*/") {
                            break
                        }
                        j += 1
                    }
                    i = j + 1
                } else {
                    i += 1
                }
                let indent = String(repeating: "    ", count: indentLevel)
                resultLines.append(
                    contentsOf: reindentBlockComment(lines: commentLines, indentPrefix: indent))
                continue
            }

            // Sort consecutive lyric lines by ascending stanza index
            if parseLyricLine(line) != nil {
                var lyricGroup: [(offset: Int, stanzaSortKey: Int, formatted: String)] = []
                var j = i
                var offset = 0
                while j < rawLines.count,
                    let formattedLyric = formatLyricLine(rawLines[j], indent: indentLevel)
                {
                    lyricGroup.append(
                        (
                            offset: offset,
                            stanzaSortKey: formattedLyric.stanzaSortKey,
                            formatted: formattedLyric.formatted
                        ))
                    offset += 1
                    j += 1
                }
                let sortedGroup = lyricGroup.sorted {
                    if $0.stanzaSortKey == $1.stanzaSortKey {
                        return $0.offset < $1.offset
                    }
                    return $0.stanzaSortKey < $1.stanzaSortKey
                }
                resultLines.append(contentsOf: sortedGroup.map(\.formatted))
                i = j
                continue
            }

            let trimmedNoComment = stripInlineComment(from: trimmed)

            if indentLevel == 0 {
                let isEntryStart = trimmedNoComment.hasSuffix("{") && !trimmedNoComment.hasPrefix("->")
                let isPlaybackLine = trimmedNoComment.hasPrefix("->")

                if inPlaybackFlow && !isPlaybackLine {
                    resultLines.append(
                        formatLine(
                            line,
                            indent: 1,
                            addOuterBarlines: false,
                            playbackContinuation: true
                        )
                    )
                    i += 1
                    continue
                }

                if isEntryStart || (isPlaybackLine && !inPlaybackFlow) {
                    if let last = resultLines.last,
                        !last.trimmingCharacters(in: .whitespaces).isEmpty,
                        !last.trimmingCharacters(in: .whitespaces).hasSuffix("*/")
                    {
                        resultLines.append("")
                    }
                }

                if isPlaybackLine {
                    let playbackIndent = inPlaybackFlow ? 1 : 0
                    let formattedLine = formatLine(line, indent: playbackIndent)
                    resultLines.append(formattedLine)
                    inPlaybackFlow = !trimmedNoComment.hasSuffix("->#")
                    i += 1
                    continue
                } else {
                    inPlaybackFlow = false
                }
            }

            if indentLevel > 0, let gridSize = parseGridSubdivisionLine(trimmedNoComment) {
                activeGridSize = gridSize
            }
            let shouldAddOuterBarlines = indentLevel > 0 && (activeGridSize ?? 4) <= 32
            let formattedLine = formatLine(
                line,
                indent: indentLevel,
                addOuterBarlines: shouldAddOuterBarlines,
                hasBreathSinceLastUnit: &hasBreathSinceLastUnit
            )
            if !formattedLine.trimmingCharacters(in: .whitespaces).isEmpty {
                resultLines.append(formattedLine)
            }

            if trimmedNoComment.hasSuffix("{") {
                activeGridSize = nil
                hasBreathSinceLastUnit = false
                indentLevel += 1
            }
            i += 1
        }

        // Clean up excessive empty lines (> 1 consecutive empty line to 1)
        var finalLines: [String] = []
        var emptyCount = 0
        for l in resultLines {
            if l.trimmingCharacters(in: .whitespaces).isEmpty {
                emptyCount += 1
                if emptyCount <= 1 {
                    finalLines.append("")
                }
            } else {
                emptyCount = 0
                finalLines.append(l)
            }
        }

        while finalLines.first == "" {
            finalLines.removeFirst()
        }
        while finalLines.last == "" {
            finalLines.removeLast()
        }

        guard !finalLines.isEmpty else {
            return source.isEmpty ? "" : "\n"
        }

        return finalLines.joined(separator: "\n") + "\n"
    }

    /// Renames all occurrences of an instrument across paragraphs in a TMD source string.
}
