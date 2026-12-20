import IntertextCore

/// A Markdown emphasis span: `*em*`, `_em_`, `**strong**`, or `__strong__`.
public struct MarkdownEmphasis: Sendable, Equatable {
    public var marker: MarkdownEmphasisMarker
    public var children: [MarkdownInline]
    /// The span of `children`, excluding both delimiter runs.
    public var contentSpan: SourceSpan
    /// The full span, including both delimiter runs.
    public var span: SourceSpan

    public init(marker: MarkdownEmphasisMarker, children: [MarkdownInline], contentSpan: SourceSpan, span: SourceSpan) {
        self.marker = marker
        self.children = children
        self.contentSpan = contentSpan
        self.span = span
    }
}
