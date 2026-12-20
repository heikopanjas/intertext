import IntertextCore

/// An inline-level node in the loss-preserving org syntax tree.
public enum OrgInline: Sendable, Equatable {
    case text(OrgText)
    case link(OrgLink)
    case emphasis(OrgEmphasis)
    case literal(OrgLiteral)
}

extension OrgInline {
    public var span: SourceSpan {
        switch self {
            case .text(let node):
                return node.span
            case .link(let node):
                return node.span
            case .emphasis(let node):
                return node.span
            case .literal(let node):
                return node.span
        }
    }
}
