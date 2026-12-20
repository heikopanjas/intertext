import IntertextCore

/// One parsed, normalized file of a workspace.
public struct WorkspaceFile: Sendable, Equatable {
    public var tree: ParsedSyntaxTree
    /// The normalized document; its `id` is the provisional ID while `idInsertion` is pending.
    public var document: Document
    /// Normalization diagnostics.
    public var diagnostics: [Diagnostic]
    /// The edit that writes the provisional ID into the file, while the file has no ID carrier.
    public var idInsertion: SourceEdit?

    public init(tree: ParsedSyntaxTree, document: Document, diagnostics: [Diagnostic] = [], idInsertion: SourceEdit? = nil) {
        self.tree = tree
        self.document = document
        self.diagnostics = diagnostics
        self.idInsertion = idInsertion
    }
}
