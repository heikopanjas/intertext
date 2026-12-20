import IntertextCore

/// A loss-preserving Markdown syntax tree.
///
/// `nodes`' `fullSpan`s tile `source` exactly: `reconstructedSource` rebuilds
/// the original text losslessly from them.
public struct MarkdownSyntaxTree: Sendable, Equatable {
    /// The exact source this tree was parsed from. All spans index into it.
    public var source: String
    public var nodes: [MarkdownNode]
    public var diagnostics: [Diagnostic]

    public init(source: String, nodes: [MarkdownNode] = [], diagnostics: [Diagnostic] = []) {
        self.source = source
        self.nodes = nodes
        self.diagnostics = diagnostics
    }

    /// The source text covered by `span`, or `nil` if the span does not land on character boundaries.
    public func text(of span: SourceSpan) -> Substring? {
        return self.source.substring(in: span)
    }

    /// Concatenation of every node's full span, in order.
    ///
    /// Equals `source` for any well-formed parse — this is the tree's
    /// loss-preservation contract expressed as code. `substring(in:)` walks
    /// UTF-8 offsets from the start of `source` each call, so this is O(n²)
    /// in source length; it is meant for small fixtures and tests, not a
    /// production hot path.
    public var reconstructedSource: String {
        return self.nodes.reduce(into: "") { result, node in
            result += String(self.text(of: node.fullSpan) ?? "")
        }
    }
}
