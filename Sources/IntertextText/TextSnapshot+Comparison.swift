extension TextSnapshot {

    /// Whether the text in `range` has the same bytes as `other` in `otherRange`. Both ranges
    /// must lie inside their texts.
    ///
    /// Two snapshots of one document share the chunks no edit touched. Those are recognized by
    /// their place in memory, so comparing a text with its next revision costs a few steps per
    /// chunk; only bytes that aren't shared are read.
    package func isIdentical(in range: Range<Int>, to other: TextSnapshot, in otherRange: Range<Int>) -> Bool {
        guard range.count == otherRange.count else {
            return false
        }
        let left = self.slices(in: range)
        let right = other.slices(in: otherRange)
        var leftIndex = 0
        var rightIndex = 0
        var leftOffset = 0
        var rightOffset = 0
        var remaining = range.count
        while remaining > 0 {
            let count = min(left[leftIndex].count - leftOffset, right[rightIndex].count - rightOffset)
            guard Self.areIdentical(left[leftIndex], from: leftOffset, right[rightIndex], from: rightOffset, count: count) == true else {
                return false
            }
            remaining -= count
            leftOffset += count
            rightOffset += count
            if leftOffset == left[leftIndex].count {
                leftIndex += 1
                leftOffset = 0
            }
            if rightOffset == right[rightIndex].count {
                rightIndex += 1
                rightOffset = 0
            }
        }
        return true
    }

    private func slices(in range: Range<Int>) -> [ArraySlice<UInt8>] {
        var slices: [ArraySlice<UInt8>] = []
        TextTree.appendSlices(self.root, from: range.lowerBound, to: range.upperBound, into: &slices)
        return slices
    }

    private static func areIdentical(_ left: ArraySlice<UInt8>, from leftOffset: Int, _ right: ArraySlice<UInt8>, from rightOffset: Int, count: Int) -> Bool {
        return left.withUnsafeBufferPointer { left in
            return right.withUnsafeBufferPointer { right in
                let left = left[leftOffset ..< leftOffset + count]
                let right = right[rightOffset ..< rightOffset + count]
                return UnsafeBufferPointer(rebasing: left).baseAddress == UnsafeBufferPointer(rebasing: right).baseAddress || left.elementsEqual(right)
            }
        }
    }
}
