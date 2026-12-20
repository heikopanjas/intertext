/// A normalized list with ordered or unordered items.
public struct ListBlock: Sendable, Equatable {
    public var kind: ListKind
    public var items: [ListItem]
    /// org's `#+NAME:` label, a local anchor for `::name` links. `nil` when absent.
    public var name: String?
    /// The block's stable fragment ID (org `#+ATTR_INTERTEXT: :id`, Markdown `<!-- id: … -->`).
    /// `nil` when absent or unusable.
    public var id: String?
    public var span: SourceSpan?

    public init(kind: ListKind, items: [ListItem], name: String? = nil, id: String? = nil, span: SourceSpan? = nil) {
        self.kind = kind
        self.items = items
        self.name = name
        self.id = id
        self.span = span
    }
}
