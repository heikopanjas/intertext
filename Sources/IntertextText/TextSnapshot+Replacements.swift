extension TextSnapshot {

    /// A snapshot with all `replacements` applied as one change. Every range refers to this
    /// snapshot, so callers never adjust offsets for the replacements before it.
    ///
    /// Throws ``TextEditError/overlappingReplacements(_:_:)`` when two ranges overlap, and
    /// ``TextEditError/invalidRange(_:)`` when a range lies outside the text or splits a
    /// scalar.
    public func replacing(_ replacements: [TextReplacement]) throws(TextEditError) -> TextSnapshot {
        return try self.change(replacements).snapshot
    }

    /// The snapshot after `replacements`, and the change that describes them, with its
    /// inverse. See `replacing(_:)` for the rules.
    func change(_ replacements: [TextReplacement]) throws(TextEditError) -> (snapshot: TextSnapshot, change: TextChange) {
        let ordered = try TextReplacement.ordered(replacements)
        for replacement in ordered where self.isValid(replacement.range) == false {
            throw TextEditError.invalidRange(replacement.range)
        }
        var inverse: [TextReplacement] = []
        var delta = 0
        for replacement in ordered {
            let start = replacement.range.lowerBound + delta
            let length = replacement.text.utf8.count
            inverse.append(TextReplacement(range: start ..< start + length, text: self.string(in: replacement.range)))
            delta += length - replacement.range.count
        }
        // Applying from the end keeps the earlier ranges' offsets valid.
        var snapshot = self
        for replacement in ordered.reversed() {
            snapshot = snapshot.uncheckedReplacing(replacement.range, with: replacement.text)
        }
        return (snapshot, TextChange(replacements: ordered, inverse: inverse))
    }

    /// `true` when both ends of `range` are scalar boundaries inside the text.
    func isValid(_ range: Range<Int>) -> Bool {
        return self.isScalarBoundary(range.lowerBound) == true && self.isScalarBoundary(range.upperBound) == true
    }
}
