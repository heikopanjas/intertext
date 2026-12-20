/// General text kept exactly as written: every space, tab, blank line, and line terminator.
///
/// The projection of a plain text document. Unlike a paragraph, its text isn't normalized,
/// and unlike a raw block, it isn't a fallback for syntax Intertext doesn't support yet.
public struct VerbatimBlock: Sendable, Equatable {
    public var text: String
    public var span: SourceSpan?

    public init(text: String, span: SourceSpan? = nil) {
        self.text = text
        self.span = span
    }
}
