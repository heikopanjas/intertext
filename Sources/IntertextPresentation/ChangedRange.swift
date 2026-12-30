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
    /// each in the coordinates of the text before it. `nil` when they name places outside it
    /// or don't produce a text of `newLength` bytes. Whether the texts agree outside the
    /// range is for `isConfirmed(by:and:)` to say.
    init?(oldLength: Int, newLength: Int, changes: [[TextReplacement]]) {
        var length = oldLength
        var prefix = oldLength
        var suffix = oldLength
        for replacements in changes {
            var next = length
            for replacement in replacements {
                guard replacement.range.lowerBound >= 0, replacement.range.upperBound <= length else {
                    return nil
                }
                prefix = min(prefix, replacement.range.lowerBound)
                suffix = min(suffix, length - replacement.range.upperBound)
                next += replacement.text.utf8.count - replacement.range.count
            }
            guard next >= prefix else {
                return nil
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

    /// Whether `old` and `new`, texts of the lengths the range was made for, are the same
    /// outside it.
    func isConfirmed(by old: TextSnapshot, and new: TextSnapshot) -> Bool {
        return old.isIdentical(in: 0 ..< self.start, to: new, in: 0 ..< self.start) == true
            && old.isIdentical(in: self.oldEnd ..< old.utf8Count, to: new, in: self.newEnd ..< new.utf8Count) == true
    }
}
