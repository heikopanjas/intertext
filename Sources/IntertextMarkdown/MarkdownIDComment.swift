import IntertextCore

/// A Intertext ID comment, `<!-- id: 8c47e1d2-… -->`, kept byte-exact in the syntax tree.
public struct MarkdownIDComment: Sendable, Equatable {
    /// The ID as written, without validation.
    public var id: String
    public var idSpan: SourceSpan
    /// The comment verbatim, from `<!--` through `-->`.
    public var text: String
    /// From `<!--` through `-->`.
    public var span: SourceSpan

    public init(id: String, idSpan: SourceSpan, text: String, span: SourceSpan) {
        self.id = id
        self.idSpan = idSpan
        self.text = text
        self.span = span
    }
}
