/// A normalized list with ordered or unordered items.
public struct ListBlock: Sendable, Equatable {
    public var kind: ListKind
    public var items: [ListItem]
    /// org's `#+NAME:` label, a local anchor for `::name` links. `nil` when absent.
    public var name: String?
    public var span: SourceSpan?

    public init(kind: ListKind, items: [ListItem], name: String? = nil, span: SourceSpan? = nil) {
        self.kind = kind
        self.items = items
        self.name = name
        self.span = span
    }
}
