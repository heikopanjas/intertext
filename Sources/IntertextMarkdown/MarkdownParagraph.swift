import IntertextCore

/// A run of one or more consecutive non-blank, non-special lines.
public struct MarkdownParagraph: Sendable, Equatable {
    public var inlines: [MarkdownInline]
    /// First character of the first line through the last character of the last line.
    public var span: SourceSpan
    /// `span` plus the last line's terminator.
    public var fullSpan: SourceSpan

    public init(inlines: [MarkdownInline], span: SourceSpan, fullSpan: SourceSpan) {
        self.inlines = inlines
        self.span = span
        self.fullSpan = fullSpan
    }
}
