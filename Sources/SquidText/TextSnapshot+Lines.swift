extension TextSnapshot {

    /// The number of lines: one more than the number of line terminators, so an empty text
    /// has one empty line and a text ending in a terminator ends with an empty line.
    public var lineCount: Int {
        return TextTree.metrics(self.root).lineBreaks + 1
    }

    /// The line at zero-based `index`, or `nil` when there is no such line.
    public func line(at index: Int) -> TextLine? {
        guard index >= 0, index < self.lineCount else {
            return nil
        }
        return self.makeLine(index)
    }

    /// The zero-based index of the line containing `offset`, or `nil` outside the text. An
    /// offset at the end of a line's content, or inside its terminator, belongs to that line.
    public func lineIndex(at offset: Int) -> Int? {
        guard offset >= 0, offset <= self.utf8Count else {
            return nil
        }
        return self.uncheckedLineIndex(at: offset)
    }

    /// The terminator for newly inserted line breaks: the document's first terminator, or LF
    /// when it has none. Existing terminators are never changed.
    public var lineTerminator: String {
        guard self.lineCount > 1 else {
            return "\n"
        }
        let end = self.lineStart(1)
        return self.string(in: (end - self.terminatorLength(endingAt: end)) ..< end)
    }

    // MARK: - Internal

    /// The line at `index`, which must exist.
    func makeLine(_ index: Int) -> TextLine {
        let start = self.lineStart(index)
        guard index + 1 < self.lineCount else {
            return TextLine(index: index, range: start ..< self.utf8Count, fullRange: start ..< self.utf8Count)
        }
        let end = self.lineStart(index + 1)
        return TextLine(index: index, range: start ..< (end - self.terminatorLength(endingAt: end)), fullRange: start ..< end)
    }

    /// The index of the line containing `offset`, which must lie inside the text.
    func uncheckedLineIndex(at offset: Int) -> Int {
        let lineBreaks = self.prefix(offset).lineBreaks
        // The CR of a CRLF already counts the break, but the offset is still on the CR's line.
        return self.isInsideCRLF(offset) == true ? lineBreaks - 1 : lineBreaks
    }

    /// The offset where line `index` starts, which must exist.
    func lineStart(_ index: Int) -> Int {
        let end = TextTree.seek(self.root, index) { $0.lineBreaks }.utf8
        return self.isInsideCRLF(end) == true ? end + 1 : end
    }

    /// The length of the terminator ending just before `end`: 2 for CRLF, else 1.
    private func terminatorLength(endingAt end: Int) -> Int {
        return self.isInsideCRLF(end - 1) == true ? 2 : 1
    }
}
