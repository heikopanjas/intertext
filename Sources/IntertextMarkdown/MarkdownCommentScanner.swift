import IntertextCore

/// Recognizes Intertext's two HTML comments at a scanner positioned on `<!--`: an ID comment,
/// `<!-- id: value -->`, and a transclusion marker, `<!-- transclude options -->`.
///
/// On success the scanner is left after `-->`; on failure it is left untouched. Any other
/// comment is not recognized, so it stays ordinary text.
enum MarkdownCommentScanner {
    static func idComment(_ scanner: inout SourceScanner) -> MarkdownIDComment? {
        let checkpoint = scanner
        let start = scanner.location
        let startIndex = scanner.index
        guard Self.open(&scanner, keyword: "id:") == true else {
            scanner = checkpoint
            return nil
        }
        scanner.advance(while: { $0 == " " })
        let idStart = scanner.location
        let idStartIndex = scanner.index
        while let character = scanner.current, character != " ", Self.atClose(scanner) == false {
            scanner.advance()
        }
        let id = scanner.text(from: idStartIndex)
        let idSpan = scanner.span(from: idStart)
        scanner.advance(while: { $0 == " " })
        guard id.isEmpty == false, scanner.match("-->") == true else {
            scanner = checkpoint
            return nil
        }
        return MarkdownIDComment(id: String(id), idSpan: idSpan, text: String(scanner.text(from: startIndex)), span: scanner.span(from: start))
    }

    static func transclusionMarker(_ scanner: inout SourceScanner) -> MarkdownTransclusionMarker? {
        let checkpoint = scanner
        let start = scanner.location
        let startIndex = scanner.index
        guard Self.open(&scanner, keyword: "transclude") == true, scanner.current == " " || Self.atClose(scanner) == true else {
            scanner = checkpoint
            return nil
        }
        scanner.advance(while: { $0 == " " })
        let optionsStart = scanner.location
        let optionsStartIndex = scanner.index
        var optionsEnd = optionsStart
        var optionsEndIndex = optionsStartIndex
        while scanner.isAtEnd == false, Self.atClose(scanner) == false {
            if scanner.current != " " {
                scanner.advance()
                optionsEnd = scanner.location
                optionsEndIndex = scanner.index
                continue
            }
            scanner.advance()
        }
        guard scanner.match("-->") == true else {
            scanner = checkpoint
            return nil
        }
        let options = scanner.text[optionsStartIndex ..< optionsEndIndex]
        let optionsSpan: SourceSpan? = options.isEmpty == true ? nil : SourceSpan(start: optionsStart, end: optionsEnd)
        return MarkdownTransclusionMarker(options: String(options), optionsSpan: optionsSpan, text: String(scanner.text(from: startIndex)), span: scanner.span(from: start))
    }

    /// Consumes `<!--`, spaces, and `keyword`.
    private static func open(_ scanner: inout SourceScanner, keyword: String) -> Bool {
        guard scanner.match("<!--") == true else {
            return false
        }
        scanner.advance(while: { $0 == " " })
        return scanner.match(keyword)
    }

    private static func atClose(_ scanner: SourceScanner) -> Bool {
        return scanner.current == "-" && scanner.peek(1) == "-" && scanner.peek(2) == ">"
    }
}
