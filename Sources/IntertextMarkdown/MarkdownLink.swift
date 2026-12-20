import IntertextCore

/// A Markdown inline link: `[label](destination "title")`.
public struct MarkdownLink: Sendable, Equatable {
    public var label: [MarkdownInline]
    public var labelSpan: SourceSpan
    /// Verbatim destination, with the `<`/`>` wrapper removed when the angle-bracket form was used.
    public var destination: String
    public var destinationSpan: SourceSpan
    /// Link title with its surrounding quote/paren delimiters removed.
    public var title: String?
    public var titleSpan: SourceSpan?
    public var span: SourceSpan

    public init(
        label: [MarkdownInline],
        labelSpan: SourceSpan,
        destination: String,
        destinationSpan: SourceSpan,
        title: String? = nil,
        titleSpan: SourceSpan? = nil,
        span: SourceSpan
    ) {
        self.label = label
        self.labelSpan = labelSpan
        self.destination = destination
        self.destinationSpan = destinationSpan
        self.title = title
        self.titleSpan = titleSpan
        self.span = span
    }
}
