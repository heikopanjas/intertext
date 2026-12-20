import IntertextCode
import IntertextCore
import IntertextMarkdown
import IntertextOrg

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

    /// The format the tree was parsed in.
    public var format: SourceFormat {
        switch self {
            case .org:
                return .org
            case .markdown:
                return .markdown
            case .text:
                return .text
            case .code:
                return .code
        }
    }

    /// The language identifier of a code file; `nil` for every other format.
    public var language: String? {
        if case .code(_, let language) = self {
            return language.id
        }
        return nil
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

    /// Parses `source` in the same format as this tree, such as a newer text of the same file.
    public func reparsed(_ source: String) -> ParsedSyntaxTree {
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
