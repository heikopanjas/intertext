import IntertextCore

/// A block-level node in the loss-preserving Markdown syntax tree.
///
/// Mirrors `OrgNode`'s shape (blank/unknown trivia keep the tree lossless,
/// spans tile the source) without sharing a base type with it — the two
/// formats diverge too much for that to stay clean as scope grows.
public enum MarkdownNode: Sendable, Equatable {
    /// Only ever the first node of a tree.
    case frontMatter(MarkdownFrontMatter)
    case heading(MarkdownHeading)
    case paragraph(MarkdownParagraph)
    case fencedCodeBlock(MarkdownFencedCodeBlock)
    case list(MarkdownList)
    /// A line holding only an ID comment, for the block directly below.
    case idLine(MarkdownIDLine)
    case blank(MarkdownBlankLines)
    case unknown(MarkdownUnknownLines)
}

extension MarkdownNode {
    public var fullSpan: SourceSpan {
        switch self {
            case .frontMatter(let node):
                return node.fullSpan
            case .heading(let node):
                return node.fullSpan
            case .paragraph(let node):
                return node.fullSpan
            case .fencedCodeBlock(let node):
                return node.fullSpan
            case .list(let node):
                return node.fullSpan
            case .idLine(let node):
                return node.fullSpan
            case .blank(let node):
                return node.fullSpan
            case .unknown(let node):
                return node.fullSpan
        }
    }
}
