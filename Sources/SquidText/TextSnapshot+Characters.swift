extension TextSnapshot {

    /// How many bytes a character lookup reads past the offset at first. The window doubles
    /// for a grapheme cluster longer than this.
    static let characterWindow = 64

    /// How far back a character lookup searches for a known cluster boundary before it falls
    /// back to the start of the line.
    static let characterScanLimit = 256

    /// The end of the grapheme cluster that contains `offset`: where a caret moving forward by
    /// one character lands. `nil` when `offset` isn't a scalar boundary before the end of the
    /// text.
    ///
    /// The lookup reads only a small window around the offset, so it costs the same on a
    /// 1 MiB line as on a short one, unless the line has no ASCII text near the offset.
    public func characterBoundary(after offset: Int) -> Int? {
        guard offset < self.utf8Count, self.isScalarBoundary(offset) == true else {
            return nil
        }
        let start = self.safeBoundary(atOrBefore: offset)
        var width = Self.characterWindow
        var end = start
        var position = start
        // A cluster that reaches the window's end may continue past it: widen and retry.
        repeat {
            end = self.scalarBoundary(atOrAfter: min(offset + width, self.utf8Count))
            position = start
            for character in self.string(in: start ..< end) {
                position += character.utf8.count
                if position > offset {
                    break
                }
            }
            width *= 2
        } while position == end && end < self.utf8Count
        return position
    }

    /// The start of the grapheme cluster that ends at or contains `offset - 1`: where a caret
    /// moving back by one character lands. `nil` when `offset` isn't a scalar boundary after
    /// the start of the text.
    public func characterBoundary(before offset: Int) -> Int? {
        guard offset > 0, self.isScalarBoundary(offset) == true else {
            return nil
        }
        let start = self.safeBoundary(atOrBefore: offset - 1)
        var boundary = start
        var position = start
        for character in self.string(in: start ..< offset) {
            boundary = position
            position += character.utf8.count
        }
        return boundary
    }

    /// `true` when `offset` is a grapheme-cluster boundary inside the text, where a caret may
    /// stand. The middle of a CRLF and the inside of a combining sequence are not.
    public func isCharacterBoundary(_ offset: Int) -> Bool {
        if offset == 0 || offset == self.utf8Count {
            return true
        }
        guard offset < self.utf8Count, let start = self.characterBoundary(before: offset) else {
            return false
        }
        return self.characterBoundary(after: start) == offset
    }

    // MARK: - Internal

    /// A cluster boundary at or before `position`, found without reading far back: the
    /// nearest offset after a line terminator or between two ASCII characters other than CR
    /// LF. When none lies within `characterScanLimit` bytes, the start of the line, which is
    /// always a boundary.
    func safeBoundary(atOrBefore position: Int) -> Int {
        for candidate in stride(from: position, to: max(0, position - Self.characterScanLimit), by: -1) where self.isSafeBoundary(candidate) == true {
            return candidate
        }
        return self.lineStart(self.uncheckedLineIndex(at: position))
    }

    /// `true` when Unicode's cluster rules put a boundary at `offset`, judged from the two
    /// bytes around it alone: after LF, after a CR not followed by LF, and between two ASCII
    /// characters. `offset` lies in `1 ..< utf8Count`.
    private func isSafeBoundary(_ offset: Int) -> Bool {
        let previous = self.byte(at: offset - 1)
        let next = self.byte(at: offset)
        if previous == TextMetrics.lineFeed {
            return true
        }
        if previous == TextMetrics.carriageReturn {
            return next != TextMetrics.lineFeed
        }
        return previous.map { $0 < 0x80 } == true && next.map { $0 < 0x80 } == true
    }

    /// The first scalar boundary at or after `offset`, which lies inside the text.
    private func scalarBoundary(atOrAfter offset: Int) -> Int {
        var boundary = offset
        while self.isScalarBoundary(boundary) == false {
            boundary += 1
        }
        return boundary
    }
}
