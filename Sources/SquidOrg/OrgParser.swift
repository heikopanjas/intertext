import SquidCore

/// A hand-written org-mode parser producing a loss-preserving `OrgSyntaxTree`.
public struct OrgParser: Parser, Sendable {
    public var configuration: OrgParserConfiguration

    public init(configuration: OrgParserConfiguration = .default) {
        self.configuration = configuration
    }

    public func parse(_ source: String) throws -> OrgSyntaxTree {
        return self.syntaxTree(source)
    }

    /// Parses `source`. Parsing never fails: malformed input degrades to unknown lines, so
    /// this is `parse(_:)` without `throws`.
    /// - Parameter source: The exact text to parse.
    /// - Returns: The loss-preserving syntax tree.
    public func syntaxTree(_ source: String) -> OrgSyntaxTree {
        return OrgSyntaxTree(source: source, nodes: OrgBlockParser(configuration: self.configuration).parse(source))
    }
}
