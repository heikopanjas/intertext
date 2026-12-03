import SquidCode
import SquidMarkdown
import SquidOrg

/// A file's loss-preserving syntax tree, in its own format. Plain text and source code have
/// no syntax tree; their source is kept as it is.
public enum ParsedSyntaxTree: Sendable, Equatable {
    case org(OrgSyntaxTree)
    case markdown(MarkdownSyntaxTree)
    case text(String)
    case code(String, language: CodeLanguage)

    /// The exact source the tree was parsed from.
    public var source: String {
        switch self {
            case .org(let tree):
                return tree.source
            case .markdown(let tree):
                return tree.source
            case .text(let source):
                return source
            case .code(let source, _):
                return source
        }
    }

    /// Whether the file is org or Markdown: prose with links, which gets a provisional ID
    /// when it has none.
    var isProse: Bool {
        switch self {
            case .org:
                return true
            case .markdown:
                return true
            case .text:
                return false
            case .code:
                return false
        }
    }

    /// Parses `source` in the same format as this tree.
    func reparsed(_ source: String) -> ParsedSyntaxTree {
        switch self {
            case .org:
                return .org(OrgParser().syntaxTree(source))
            case .markdown:
                return .markdown(MarkdownParser().syntaxTree(source))
            case .text:
                return .text(source)
            case .code(_, let language):
                return .code(source, language: language)
        }
    }
}
