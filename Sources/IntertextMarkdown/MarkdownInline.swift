import IntertextCore

/// An inline-level node in the loss-preserving Markdown syntax tree.
public enum MarkdownInline: Sendable, Equatable {
    case text(MarkdownText)
    case link(MarkdownLink)
    case emphasis(MarkdownEmphasis)
    case codeSpan(MarkdownCodeSpan)
    case idComment(MarkdownIDComment)
    case transclusionMarker(MarkdownTransclusionMarker)
}

extension MarkdownInline {
    public var span: SourceSpan {
        switch self {
            case .text(let node):
                return node.span
            case .link(let node):
                return node.span
            case .emphasis(let node):
                return node.span
            case .codeSpan(let node):
                return node.span
            case .idComment(let node):
                return node.span
            case .transclusionMarker(let node):
                return node.span
        }
    }
}
