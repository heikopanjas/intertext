/// A position in a presentation snapshot: a block's index and a UTF-8 offset into the block's
/// text, the concatenation of its runs.
public struct PresentationPosition: Sendable, Hashable {
    public var block: Int
    public var offset: Int

    public init(block: Int, offset: Int) {
        self.block = block
        self.offset = offset
    }
}
