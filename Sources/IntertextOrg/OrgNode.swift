import IntertextCore

/// A block-level node in the loss-preserving org syntax tree.
///
/// `OrgNode.split` guarantees that consecutive nodes' `fullSpan`s tile the
/// source with no gaps or overlaps: `.blank` and `.unknown` exist so that
/// every physical line is represented by exactly one node.
public enum OrgNode: Sendable, Equatable {
    case heading(OrgHeading)
    case paragraph(OrgParagraph)
    case sourceBlock(OrgSourceBlock)
    case list(OrgList)
    case table(OrgTable)
    case keyword(OrgKeyword)
    case transclusion(OrgTransclusion)
    /// A file-level property drawer. Heading drawers belong to their ``OrgHeading``.
    case propertyDrawer(OrgPropertyDrawer)
    case blank(OrgBlankLines)
    case unknown(OrgUnknownLines)
}

extension OrgNode {
    public var fullSpan: SourceSpan {
        switch self {
            case .heading(let node):
                return node.fullSpan
            case .paragraph(let node):
                return node.fullSpan
            case .sourceBlock(let node):
                return node.fullSpan
            case .list(let node):
                return node.fullSpan
            case .table(let node):
                return node.fullSpan
            case .keyword(let node):
                return node.fullSpan
            case .transclusion(let node):
                return node.fullSpan
            case .propertyDrawer(let node):
                return node.fullSpan
            case .blank(let node):
                return node.fullSpan
            case .unknown(let node):
                return node.fullSpan
        }
    }
}
