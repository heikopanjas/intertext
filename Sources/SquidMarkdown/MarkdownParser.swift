import SquidCore

/// A hand-written Markdown parser producing a loss-preserving `MarkdownSyntaxTree`.
public struct MarkdownParser: Parser, Sendable {
    public init() {}

    public func parse(_ source: String) throws -> MarkdownSyntaxTree {
        return self.syntaxTree(source)
    }

    /// Parses `source`. Parsing never fails: malformed input degrades to unknown lines, so
    /// this is `parse(_:)` without `throws`.
    /// - Parameter source: The exact text to parse.
    /// - Returns: The loss-preserving syntax tree.
    public func syntaxTree(_ source: String) -> MarkdownSyntaxTree {
        return MarkdownSyntaxTree(source: source, nodes: MarkdownBlockParser().parse(source))
    }
}
