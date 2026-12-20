extension String {
    /// Removes up to `indentation` leading spaces from each physical line of
    /// `self`, preserving each line's own terminator. Shared by org
    /// `#+BEGIN_SRC` bodies and Markdown fenced code bodies — the mechanism
    /// is common even though the two node models stay independent.
    public func strippingLeadingSpaces(upTo indentation: Int) -> String {
        guard indentation > 0 else {
            return self
        }
        var result = ""
        for line in SourceLine.split(self) {
            var text = line.text
            var removed = 0
            while removed < indentation, text.first == " " {
                text.removeFirst()
                removed += 1
            }
            result += text
            result += line.terminator
        }
        return result
    }

    /// The substring covered by `span`, or `nil` if its offsets are out of
    /// range or do not fall on `Character` (grapheme cluster) boundaries.
    public func substring(in span: SourceSpan) -> Substring? {
        guard
            let startUTF8 = self.utf8.index(self.utf8.startIndex, offsetBy: span.start.utf8Offset, limitedBy: self.utf8.endIndex),
            let endUTF8 = self.utf8.index(self.utf8.startIndex, offsetBy: span.end.utf8Offset, limitedBy: self.utf8.endIndex),
            let start = String.Index(startUTF8, within: self),
            let end = String.Index(endUTF8, within: self),
            start <= end
        else {
            return nil
        }
        return self[start ..< end]
    }
}
