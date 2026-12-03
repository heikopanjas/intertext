import SquidCore

/// A Squid ID comment, `<!-- id: 8c47e1d2-… -->`, kept byte-exact in the syntax tree.
public struct MarkdownIDComment: Sendable, Equatable {
    /// The ID as written, without validation.
    public var id: String
    public var idSpan: SourceSpan
    /// From `<!--` through `-->`.
    public var span: SourceSpan

    public init(id: String, idSpan: SourceSpan, span: SourceSpan) {
        self.id = id
        self.idSpan = idSpan
        self.span = span
    }
}
