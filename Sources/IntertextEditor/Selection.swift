import IntertextText

/// A selection in one document: the text between `anchor`, where the selection started, and
/// `head`, where the caret is. Both are UTF-8 offsets; when they're equal the selection is a
/// caret.
public struct Selection: Sendable, Hashable {
    public var anchor: Int
    public var head: Int
    /// Where a caret goes when text is inserted at it. A non-empty selection never grows from
    /// text inserted at its edges, whatever its affinity.
    public var affinity: SelectionAffinity

    public init(anchor: Int, head: Int, affinity: SelectionAffinity = .before) {
        self.anchor = anchor
        self.head = head
        self.affinity = affinity
    }

    /// A caret at `offset`.
    public static func caret(_ offset: Int, affinity: SelectionAffinity = .before) -> Selection {
        return Selection(anchor: offset, head: offset, affinity: affinity)
    }

    /// The selected text's range, whichever way the selection was made.
    public var range: Range<Int> {
        return min(self.anchor, self.head) ..< max(self.anchor, self.head)
    }

    public var isEmpty: Bool {
        return self.anchor == self.head
    }

    /// This selection after `replacements`, which are in text order.
    ///
    /// Offsets before a replacement stay, offsets after it shift by its change in length.
    /// Offsets inside a replaced range collapse to one end of the replacement: a caret to the
    /// end its affinity names, the start of a selection to the end, and the end of a selection
    /// to the start, so a selection inside replaced text collapses to the replacement's start.
    func mapped(through replacements: [TextReplacement]) -> Selection {
        guard self.isEmpty == false else {
            let offset = Self.map(self.head, through: replacements, after: self.affinity == .after)
            return Selection.caret(offset, affinity: self.affinity)
        }
        let end = Self.map(self.range.upperBound, through: replacements, after: false)
        let start = min(Self.map(self.range.lowerBound, through: replacements, after: true), end)
        if self.anchor < self.head {
            return Selection(anchor: start, head: end, affinity: self.affinity)
        }
        return Selection(anchor: end, head: start, affinity: self.affinity)
    }

    /// This selection with both ends where a caret may stand in `text`: an edit can join the
    /// characters around an end into one, such as a letter and a combining mark. A caret goes
    /// to the side its affinity names, and a selection takes the whole characters in.
    func snapped(in text: TextSnapshot) -> Selection {
        guard self.isEmpty == false else {
            return Selection.caret(Self.boundary(self.head, in: text, after: self.affinity == .after), affinity: self.affinity)
        }
        let start = Self.boundary(self.range.lowerBound, in: text, after: false)
        let end = Self.boundary(self.range.upperBound, in: text, after: true)
        return Selection(anchor: self.anchor < self.head ? start : end, head: self.anchor < self.head ? end : start, affinity: self.affinity)
    }

    /// `offset`, or the next character boundary after or before it when it is inside a character.
    static func boundary(_ offset: Int, in text: TextSnapshot, after: Bool) -> Int {
        guard text.isCharacterBoundary(offset) == false, let boundary = after == true ? text.characterBoundary(after: offset) : text.characterBoundary(before: offset) else {
            return offset
        }
        return boundary
    }

    /// `offset` after `replacements`. `after` decides for offsets strictly inside a replaced
    /// range and for insertions exactly at the offset; an offset at the start of a replaced
    /// range stays at its start, one at its end moves to the end of the new text.
    static func map(_ offset: Int, through replacements: [TextReplacement], after: Bool) -> Int {
        var result = offset
        // In text order, each range shifted by the replacements before it, as if they applied
        // one after another. That keeps insertions sharing an offset in their order.
        var delta = 0
        for replacement in replacements {
            let lower = replacement.range.lowerBound + delta
            let upper = replacement.range.upperBound + delta
            let length = replacement.text.utf8.count
            delta += length - replacement.range.count
            if result > upper {
                result += length - replacement.range.count
            }
            else if result >= lower {
                switch result {
                    case lower where lower < upper:
                        break
                    case upper where lower < upper:
                        result = lower + length
                    default:
                        result = after == true ? lower + length : lower
                }
            }
        }
        return result
    }
}
