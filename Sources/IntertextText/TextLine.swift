/// One line of a `TextSnapshot`, as UTF-8 offset ranges.
public struct TextLine: Sendable, Equatable {
    /// The zero-based line index. `SourceLocation.line` is this plus one.
    public let index: Int
    /// The line's content, without its terminator.
    public let range: Range<Int>
    /// The content and its terminator (CR, LF, or CRLF); equal to `range` for the last line.
    public let fullRange: Range<Int>

    public init(index: Int, range: Range<Int>, fullRange: Range<Int>) {
        self.index = index
        self.range = range
        self.fullRange = fullRange
    }
}
