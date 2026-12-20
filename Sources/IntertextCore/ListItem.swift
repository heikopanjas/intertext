/// A normalized list item containing nested blocks.
public struct ListItem: Sendable, Equatable {
    public var blocks: [Block]
    /// The item's stable fragment ID, from a Markdown `<!-- id: … -->` in the item's own
    /// text. org list items can't carry one. `nil` when absent or unusable.
    public var id: String?
    public var span: SourceSpan?

    public init(blocks: [Block], id: String? = nil, span: SourceSpan? = nil) {
        self.blocks = blocks
        self.id = id
        self.span = span
    }
}
