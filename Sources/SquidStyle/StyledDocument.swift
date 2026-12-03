/// The resolved styles for a `Document`, produced by ``Theme/resolve(_:)``.
///
/// The tree mirrors the document node for node and holds styles only, no content: walk the
/// document and the styled tree together to pair each node with its style.
public struct StyledDocument: Sendable, Equatable {
    /// The `.document` rule applied to the built-in defaults.
    public var textStyle: TextStyle
    public var blockStyle: BlockStyle
    /// One entry per `Document.blocks` element, in the same order.
    public var blocks: [StyledBlock]

    public init(textStyle: TextStyle, blockStyle: BlockStyle, blocks: [StyledBlock]) {
        self.textStyle = textStyle
        self.blockStyle = blockStyle
        self.blocks = blocks
    }
}
