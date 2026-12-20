import IntertextCore

/// An org list: a run of same-family (same marker character/delimiter),
/// same-indent items, possibly containing nested sublists.
public struct OrgList: Sendable, Equatable {
    public var kind: OrgListKind
    public var items: [OrgListItem]
    public var span: SourceSpan
    public var fullSpan: SourceSpan

    public init(kind: OrgListKind, items: [OrgListItem], span: SourceSpan, fullSpan: SourceSpan) {
        self.kind = kind
        self.items = items
        self.span = span
        self.fullSpan = fullSpan
    }
}
