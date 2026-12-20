import IntertextCore

/// One replacement in a text: the UTF-8 byte `range` is replaced by `text`. An empty range
/// inserts; empty text deletes.
public struct TextReplacement: Sendable, Hashable, Codable {
    public var range: Range<Int>
    public var text: String

    public init(range: Range<Int>, text: String) {
        self.range = range
        self.text = text
    }

    /// The replacement a `SourceEdit` describes. Byte offsets are authoritative, so only the
    /// span's UTF-8 offsets are used; its lines and columns aren't checked.
    public init(_ edit: SourceEdit) {
        self.init(range: edit.range.start.utf8Offset ..< edit.range.end.utf8Offset, text: edit.replacement)
    }

    /// `true` when the replacement changes nothing: an empty range replaced by empty text.
    public var isEmpty: Bool {
        return self.range.isEmpty == true && self.text.isEmpty == true
    }

    /// `replacements` in text order, by lower bound and then upper bound. Insertions at the
    /// same offset keep the order they were given in, which is also the order their text ends
    /// up in.
    ///
    /// Throws ``TextEditError/overlappingReplacements(_:_:)`` when two ranges overlap.
    /// Ranges that only touch are fine.
    public static func ordered(_ replacements: [TextReplacement]) throws(TextEditError) -> [TextReplacement] {
        let ordered = replacements.enumerated().sorted { left, right in
            return (left.element.range.lowerBound, left.element.range.upperBound, left.offset)
                < (right.element.range.lowerBound, right.element.range.upperBound, right.offset)
        }.map(\.element)
        for (previous, next) in zip(ordered, ordered.dropFirst()) where next.range.lowerBound < previous.range.upperBound {
            throw TextEditError.overlappingReplacements(previous.range, next.range)
        }
        return ordered
    }
}
