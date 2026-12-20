/// A normalized Intertext document independent of its source syntax.
public struct Document: Sendable, Equatable {
    /// The document's stable ID from its source (org file-level `:ID:` property, Markdown
    /// front matter `id`). `nil` when the source has none, or when the one it has is unusable.
    public var id: String?
    public var metadata: Metadata
    public var blocks: [Block]

    public init(id: String? = nil, metadata: Metadata = Metadata(), blocks: [Block] = []) {
        self.id = id
        self.metadata = metadata
        self.blocks = blocks
    }
}
