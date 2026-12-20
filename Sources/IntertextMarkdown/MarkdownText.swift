import IntertextCore

/// A verbatim run of inline text, including any interior line terminators.
public struct MarkdownText: Sendable, Equatable {
    public var text: String
    public var span: SourceSpan

    public init(text: String, span: SourceSpan) {
        self.text = text
        self.span = span
    }
}
