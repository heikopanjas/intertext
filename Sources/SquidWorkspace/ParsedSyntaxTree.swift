import SquidMarkdown
import SquidOrg

/// A file's loss-preserving syntax tree, in its own format.
public enum ParsedSyntaxTree: Sendable, Equatable {
    case org(OrgSyntaxTree)
    case markdown(MarkdownSyntaxTree)
}
