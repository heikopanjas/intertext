import SquidMarkdown
import SquidOrg

/// A file's loss-preserving syntax tree, in its own format.
public enum ParsedSyntaxTree: Sendable, Equatable {
    case org(OrgSyntaxTree)
    case markdown(MarkdownSyntaxTree)

    /// The exact source the tree was parsed from.
    public var source: String {
        switch self {
            case .org(let tree):
                return tree.source
            case .markdown(let tree):
                return tree.source
        }
    }

    /// Parses `source` in the same format as this tree.
    func reparsed(_ source: String) -> ParsedSyntaxTree {
        switch self {
            case .org:
                return .org(OrgParser().syntaxTree(source))
            case .markdown:
                return .markdown(MarkdownParser().syntaxTree(source))
        }
    }
}
