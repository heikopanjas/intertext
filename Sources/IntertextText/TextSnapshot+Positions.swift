import IntertextCore

extension TextSnapshot {

    // MARK: - Source locations

    /// The `SourceLocation` of `offset`, or `nil` when the offset lies outside the text, or
    /// isn't a grapheme-cluster boundary, which includes the middle of a CRLF.
    ///
    /// The column counts grapheme clusters from the line start, as Intertext's parsers do, so this
    /// costs O(line length).
    public func location(at offset: Int) -> SourceLocation? {
        guard self.isScalarBoundary(offset) == true, self.isInsideCRLF(offset) == false else {
            return nil
        }
        let line = self.makeLine(self.uncheckedLineIndex(at: offset))
        let content = self.string(in: line.range)
        let position = content.utf8.index(content.utf8.startIndex, offsetBy: offset - line.range.lowerBound)
        // Lines start on a cluster boundary, so checking within the line suffices.
        guard let boundary = String.Index(position, within: content) else {
            return nil
        }
        return SourceLocation(utf8Offset: offset, line: line.index + 1, column: content[..<boundary].count + 1)
    }

    /// The offset of `location`, or `nil` unless its line and column are exactly those of its
    /// UTF-8 offset in this text.
    public func offset(of location: SourceLocation) -> Int? {
        guard self.location(at: location.utf8Offset) == location else {
            return nil
        }
        return location.utf8Offset
    }

    /// The offsets of `span`, or `nil` unless both ends are valid locations in this text, in
    /// order.
    public func range(of span: SourceSpan) -> Range<Int>? {
        guard let start = self.offset(of: span.start), let end = self.offset(of: span.end), start <= end else {
            return nil
        }
        return start ..< end
    }

    // MARK: - External positions

    /// The external position of `offset`, or `nil` when the offset lies outside the text,
    /// splits a scalar, or lies inside a CRLF. Offsets inside a grapheme cluster are valid.
    public func position(at offset: Int, encoding: PositionEncoding = .utf16) -> TextPosition? {
        guard self.isScalarBoundary(offset) == true, self.isInsideCRLF(offset) == false else {
            return nil
        }
        let line = self.uncheckedLineIndex(at: offset)
        let start = self.lineStart(line)
        switch encoding {
            case .utf8:
                return TextPosition(line: line, character: offset - start)
            case .utf16:
                return TextPosition(line: line, character: self.prefix(offset).utf16 - self.prefix(start).utf16)
        }
    }

    /// The offset of an external position, or `nil` when its line doesn't exist, its
    /// character is negative, or it falls inside a scalar (such as between the two halves of
    /// a UTF-16 surrogate pair).
    ///
    /// As LSP specifies, a character past the end of the line means the end of the line's
    /// content, before its terminator.
    public func offset(of position: TextPosition, encoding: PositionEncoding = .utf16) -> Int? {
        guard position.character >= 0, let line = self.line(at: position.line) else {
            return nil
        }
        switch encoding {
            case .utf8:
                let offset = line.range.lowerBound + min(position.character, line.range.count)
                return self.isScalarBoundary(offset) == true ? offset : nil
            case .utf16:
                // The smaller one first: a client may send the largest number there is for the end of a line.
                let start = self.prefix(line.range.lowerBound).utf16
                let target = start + min(position.character, self.prefix(line.range.upperBound).utf16 - start)
                let found = TextTree.seek(self.root, target) { $0.utf16 }
                return found.utf16 == target ? found.utf8 : nil
        }
    }
}
