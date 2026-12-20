import IntertextCore

/// A Markdown list: a run of same-family (same marker character/delimiter),
/// same-indent items, possibly containing nested sublists.
public struct MarkdownList: Sendable, Equatable {
    public var kind: MarkdownListKind
    public var items: [MarkdownListItem]
    public var span: SourceSpan
    public var fullSpan: SourceSpan

    public init(kind: MarkdownListKind, items: [MarkdownListItem], span: SourceSpan, fullSpan: SourceSpan) {
        self.kind = kind
        self.items = items
        self.span = span
        self.fullSpan = fullSpan
    }
}
