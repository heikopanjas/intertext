import IntertextText

/// The part of a text that a chain of changes touched: the text before `start` and after
/// `oldEnd` (`newEnd` in the new text) is unchanged.
struct ChangedRange: Sendable, Equatable {
    let start: Int
    let oldEnd: Int
    let newEnd: Int

    /// How far the unchanged text after the change moved.
    var delta: Int {
        return self.newEnd - self.oldEnd
    }

    /// The range that `changes` touched, applied in order to a text of `oldLength` bytes,
    /// each in the coordinates of the text before it. `nil` when they don't produce a text
    /// of `newLength` bytes.
    init?(oldLength: Int, newLength: Int, changes: [[TextReplacement]]) {
        var length = oldLength
        var prefix = oldLength
        var suffix = oldLength
        for replacements in changes {
            var next = length
            for replacement in replacements {
                prefix = min(prefix, replacement.range.lowerBound)
                suffix = min(suffix, length - replacement.range.upperBound)
                next += replacement.text.utf8.count - replacement.range.count
            }
            length = next
        }
        guard length == newLength else {
            return nil
        }
        // A replacement with the same text can make the unchanged ends overlap.
        suffix = min(suffix, oldLength - prefix, newLength - prefix)
        self.start = prefix
        self.oldEnd = oldLength - suffix
        self.newEnd = newLength - suffix
    }
}
