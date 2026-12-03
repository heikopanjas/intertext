/// One physical source line, with its terminator preserved separately.
///
/// `SourceLine.split` tiles its source exactly: every line's `fullSpan`
/// covers `text` plus `terminator`, and successive lines' `fullSpan`s abut
/// with no gaps or overlaps.
package struct SourceLine: Sendable, Equatable {
    /// Line content, excluding the terminator.
    package let text: Substring
    /// `"\n"`, `"\r\n"`, `"\r"`, or `""` for a final line with no terminator.
    package let terminator: Substring
    /// Covers `text` only.
    package let span: SourceSpan
    /// Covers `text` + `terminator`.
    package let fullSpan: SourceSpan

    package init(text: Substring, terminator: Substring, span: SourceSpan, fullSpan: SourceSpan) {
        self.text = text
        self.terminator = terminator
        self.span = span
        self.fullSpan = fullSpan
    }

    package var isBlank: Bool {
        return self.text.allSatisfy(\.isWhitespace)
    }

    /// Number of leading U+0020 characters. Tab policy is format-specific and lives in the format module.
    package var leadingSpaceCount: Int {
        return self.text.prefix { $0 == " " }.count
    }

    /// Splits `source` into physical lines.
    ///
    /// `""` yields `[]`. `"a"` yields one line with an empty terminator.
    /// `"a\n"` yields one line. `"a\n\n"` yields two lines, the second blank. With a
    /// `limit`, only the first `limit` lines are split off. Locations start at `location`.
    package static func split(_ source: String, startingAt location: SourceLocation = .start, limit: Int = .max) -> [SourceLine] {
        guard source.isEmpty == false else {
            return []
        }

        var lines: [SourceLine] = []
        var scanner = SourceScanner(Substring(source), startingAt: location)

        while scanner.isAtEnd == false, lines.count < limit {
            let lineStart = scanner.location
            let lineStartIndex = scanner.index
            scanner.advance(while: { $0.isLineTerminator == false })
            let textSpan = SourceSpan(start: lineStart, end: scanner.location)
            let text = scanner.text(from: lineStartIndex)

            let terminatorStartIndex = scanner.index
            if let terminator = scanner.current, terminator.isLineTerminator == true {
                scanner.advance()
            }
            let terminator = scanner.text(from: terminatorStartIndex)
            let fullSpan = SourceSpan(start: lineStart, end: scanner.location)

            lines.append(SourceLine(text: text, terminator: terminator, span: textSpan, fullSpan: fullSpan))
        }

        return lines
    }
}
