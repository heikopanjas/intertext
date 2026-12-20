/// Where a segment starts in the current text: its UTF-8 offset, its line, and the index of
/// its first block.
struct SegmentStart: Sendable, Equatable {
    var offset: Int
    var line: Int
    var block: Int
}
