extension Character {
    /// The line terminators Intertext recognizes: LF, CR, and CRLF.
    ///
    /// Deliberately narrower than `Character.isNewline`, which also matches
    /// VT, FF, NEL, LS, and PS — none of which terminate a line in org or Markdown.
    package var isLineTerminator: Bool {
        return self == "\n" || self == "\r" || self == "\r\n"
    }
}

/// A character cursor over source text that maintains UTF-8 offset, line, and column together.
///
/// `SourceScanner` is a value type: copy it to checkpoint a position, assign a
/// saved copy back to backtrack. Locations advance by iterating `Character`
/// (grapheme cluster) boundaries, so CRLF is always treated as a single unit
/// and no location ever lands mid-scalar.
///
/// `utf8Offset` counts UTF-8 bytes; `column` counts `Character`s. The two are
/// deliberately not derivable from each other for non-ASCII text.
package struct SourceScanner: Sendable {
    package let text: Substring
    package private(set) var index: Substring.Index
    package private(set) var location: SourceLocation

    /// Scans `text`, reporting locations relative to `location`.
    ///
    /// Pass the absolute start location of `text` within a larger document to
    /// obtain absolute spans while scanning a slice of it.
    package init(_ text: Substring, startingAt location: SourceLocation = .start) {
        self.text = text
        self.index = text.startIndex
        self.location = location
    }

    package init(_ source: String) {
        self.init(Substring(source), startingAt: .start)
    }

    package var isAtEnd: Bool {
        return self.index == self.text.endIndex
    }

    package var current: Character? {
        return self.isAtEnd == true ? nil : self.text[self.index]
    }

    /// The character `offset` positions ahead, or `nil` past the end. O(offset); use small offsets only.
    package func peek(_ offset: Int = 0) -> Character? {
        guard offset >= 0 else {
            return nil
        }
        var cursor = self.index
        var remaining = offset
        while remaining > 0 {
            guard cursor < self.text.endIndex else {
                return nil
            }
            self.text.formIndex(after: &cursor)
            remaining -= 1
        }
        guard cursor < self.text.endIndex else {
            return nil
        }
        return self.text[cursor]
    }

    @discardableResult
    package mutating func advance() -> Character? {
        guard self.index < self.text.endIndex else {
            return nil
        }
        let character = self.text[self.index]
        self.text.formIndex(after: &self.index)
        let offset = self.location.utf8Offset + character.utf8.count
        self.location =
            character.isLineTerminator == true
            ? SourceLocation(utf8Offset: offset, line: self.location.line + 1, column: 1)
            : SourceLocation(utf8Offset: offset, line: self.location.line, column: self.location.column + 1)
        return character
    }

    @discardableResult
    package mutating func advance(while predicate: (Character) -> Bool) -> Substring {
        let start = self.index
        while let character = self.current, predicate(character) == true {
            self.advance()
        }
        return self.text[start ..< self.index]
    }

    package mutating func advanceToEnd() -> Void {
        while self.advance() != nil {}
    }

    /// Consumes `prefix` and returns `true`, or leaves the cursor untouched and returns `false`.
    package mutating func match(_ prefix: some StringProtocol, caseInsensitive: Bool = false) -> Bool {
        let checkpoint = self
        for expected in prefix {
            guard let actual = self.current else {
                self = checkpoint
                return false
            }
            let matches =
                caseInsensitive == true
                ? actual.lowercased() == expected.lowercased()
                : actual == expected
            guard matches == true else {
                self = checkpoint
                return false
            }
            self.advance()
        }
        return true
    }

    /// Consumes a single matching character and returns `true`, or leaves the cursor untouched and returns `false`.
    package mutating func matchCharacter(_ character: Character) -> Bool {
        guard self.current == character else {
            return false
        }
        self.advance()
        return true
    }

    package func span(from start: SourceLocation) -> SourceSpan {
        return SourceSpan(start: start, end: self.location)
    }

    package func text(from start: Substring.Index) -> Substring {
        return self.text[start ..< self.index]
    }

    /// Consumes the rest of the text and returns it without leading and trailing spaces, with
    /// its span; `("", nil)` when only spaces remain. Used for keyword, property, and front
    /// matter values.
    package mutating func scanTrimmedRest() -> (text: Substring, span: SourceSpan?) {
        self.advance(while: { $0 == " " })
        let start = self.location
        let startIndex = self.index
        var end = start
        var endIndex = startIndex
        while self.isAtEnd == false {
            self.advance(while: { $0 != " " })
            end = self.location
            endIndex = self.index
            self.advance(while: { $0 == " " })
        }
        if endIndex == startIndex {
            return ("", nil)
        }
        return (self.text[startIndex ..< endIndex], SourceSpan(start: start, end: end))
    }
}
