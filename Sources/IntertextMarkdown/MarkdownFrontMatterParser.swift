import IntertextCore

/// Reads YAML front matter as a flat subset, by hand and without a YAML dependency.
///
/// Only top-level `key: value` lines with a scalar value are read. Anything else is kept in
/// the syntax tree and reported through `nil` values or unrecognized lines, never guessed at.
enum MarkdownFrontMatterParser {
    /// First characters of a value that make it something other than a plain scalar: flow
    /// collections, anchors, aliases, tags, block scalars, reserved indicators, and comments.
    private static let nonScalarIndicators: Set<Character> = ["[", "{", "&", "*", "!", "|", ">", "%", "@", "`", "#"]

    /// Parses front matter at the reader's current line, which must be the first line of the
    /// file, and advances past it. Returns `nil` without advancing when there is none or it is
    /// never closed.
    static func parse(_ reader: inout LineReader) -> MarkdownFrontMatter? {
        guard let opening = reader.peek(), Self.trimmingTrailingSpaces(opening.text) == "---" else {
            return nil
        }
        var offset = 1
        while let line = reader.peek(offset), Self.isClosingDelimiter(line) == false {
            offset += 1
        }
        guard let closing = reader.peek(offset) else {
            return nil
        }

        var entries: [MarkdownFrontMatterEntry] = []
        var unrecognizedLineSpans: [SourceSpan] = []
        for line in reader.lines[(reader.position + 1) ..< (reader.position + offset)] {
            if line.isBlank == true || line.text.drop(while: { $0 == " " }).first == "#" {
                continue
            }
            if line.text.first == " " || line.text.first == "\t" {
                // An indented line continues the previous entry, which makes its value a
                // nested or multi-line one.
                if let last = entries.indices.last {
                    entries[last].value = nil
                    entries[last].span = SourceSpan(start: entries[last].span.start, end: line.span.end)
                }
                else {
                    unrecognizedLineSpans.append(line.span)
                }
                continue
            }
            if let entry = Self.parseEntry(line) {
                entries.append(entry)
            }
            else {
                unrecognizedLineSpans.append(line.span)
            }
        }

        for _ in 0 ... offset {
            reader.advance()
        }
        return MarkdownFrontMatter(
            entries: entries,
            unrecognizedLineSpans: unrecognizedLineSpans,
            openingSpan: opening.span,
            closingSpan: closing.span,
            span: SourceSpan(start: opening.span.start, end: closing.span.end),
            fullSpan: SourceSpan(start: opening.fullSpan.start, end: closing.fullSpan.end)
        )
    }

    private static func isClosingDelimiter(_ line: SourceLine) -> Bool {
        let trimmed = Self.trimmingTrailingSpaces(line.text)
        return trimmed == "---" || trimmed == "..."
    }

    private static func trimmingTrailingSpaces(_ text: Substring) -> Substring {
        var end = text.endIndex
        while end > text.startIndex, text[text.index(before: end)] == " " {
            end = text.index(before: end)
        }
        return text[..<end]
    }

    private static func parseEntry(_ line: SourceLine) -> MarkdownFrontMatterEntry? {
        var scanner = SourceScanner(line.text, startingAt: line.span.start)
        let keyStart = scanner.location
        let key = scanner.advance(while: { $0.isLetter == true || $0.isNumber == true || $0 == "_" || $0 == "-" || $0 == "." })
        let keySpan = scanner.span(from: keyStart)
        guard key.isEmpty == false else {
            return nil
        }
        guard scanner.matchCharacter(":") == true else {
            return nil
        }
        guard scanner.isAtEnd == true || scanner.current == " " else {
            return nil
        }
        let raw = scanner.scanTrimmedRest()
        return MarkdownFrontMatterEntry(key: String(key), value: Self.scalar(raw.text), keySpan: keySpan, valueSpan: raw.span, span: line.span)
    }

    /// The scalar value `raw` spells, or `nil` when it isn't a flat scalar.
    private static func scalar(_ raw: Substring) -> String? {
        guard let first = raw.first else {
            return nil
        }
        if first == "\"" {
            return Self.doubleQuoted(raw)
        }
        if first == "'" {
            return Self.singleQuoted(raw)
        }
        if Self.nonScalarIndicators.contains(first) == true || raw.hasPrefix("- ") == true || raw.hasPrefix("? ") == true {
            return nil
        }
        let plain = Self.trimmingTrailingSpaces(Self.removingComment(raw))
        // A further ": " would make this a nested mapping, which YAML rejects on one line.
        guard plain.contains(": ") == false else {
            return nil
        }
        return String(plain)
    }

    /// `raw` up to a ` #` comment.
    private static func removingComment(_ raw: Substring) -> Substring {
        var previous: Character?
        for index in raw.indices {
            if raw[index] == "#", previous == " " {
                return raw[..<index]
            }
            previous = raw[index]
        }
        return raw
    }

    private static func doubleQuoted(_ raw: Substring) -> String? {
        var result = ""
        var index = raw.index(after: raw.startIndex)
        while index < raw.endIndex {
            let character = raw[index]
            if character == "\"" {
                return Self.isEmptyOrComment(raw[raw.index(after: index)...]) == true ? result : nil
            }
            if character == "\\" {
                let escaped = raw.index(after: index)
                guard escaped < raw.endIndex, raw[escaped] == "\"" || raw[escaped] == "\\" else {
                    return nil
                }
                result.append(raw[escaped])
                index = raw.index(after: escaped)
                continue
            }
            result.append(character)
            index = raw.index(after: index)
        }
        return nil
    }

    private static func singleQuoted(_ raw: Substring) -> String? {
        var result = ""
        var index = raw.index(after: raw.startIndex)
        while index < raw.endIndex {
            let character = raw[index]
            let next = raw.index(after: index)
            if character == "'" {
                // YAML writes a literal quote inside single quotes as two quotes.
                if next < raw.endIndex, raw[next] == "'" {
                    result.append("'")
                    index = raw.index(after: next)
                    continue
                }
                return Self.isEmptyOrComment(raw[next...]) == true ? result : nil
            }
            result.append(character)
            index = next
        }
        return nil
    }

    /// Whether only spaces, or spaces then a ` #` comment, follow a closing quote.
    private static func isEmptyOrComment(_ rest: Substring) -> Bool {
        let trimmed = rest.drop(while: { $0 == " " })
        if trimmed.isEmpty == true {
            return true
        }
        return rest.first == " " && trimmed.first == "#"
    }
}
