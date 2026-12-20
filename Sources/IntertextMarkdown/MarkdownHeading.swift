import IntertextCore

/// An ATX heading: 1-6 `#` characters, an optional title, and an optional closing `#` run.
public struct MarkdownHeading: Sendable, Equatable {
    /// 1 through 6.
    public var level: Int
    /// Span of the opening `#` run.
    public var markerSpan: SourceSpan
    public var title: [MarkdownInline]
    /// Covers the title text only; zero-width when the title is empty.
    public var titleSpan: SourceSpan
    /// Optional closing `#` run, preserved for round-tripping.
    public var closingSequenceSpan: SourceSpan?
    /// A trailing `<!-- id: … -->` comment, which is not part of the title.
    public var idComment: MarkdownIDComment?
    /// Leading space count on the heading line; 0...3.
    public var indentation: Int
    /// Line content only.
    public var span: SourceSpan
    /// Line content plus its terminator.
    public var fullSpan: SourceSpan

    public init(
        level: Int,
        markerSpan: SourceSpan,
        title: [MarkdownInline],
        titleSpan: SourceSpan,
        closingSequenceSpan: SourceSpan? = nil,
        idComment: MarkdownIDComment? = nil,
        indentation: Int,
        span: SourceSpan,
        fullSpan: SourceSpan
    ) {
        self.level = level
        self.markerSpan = markerSpan
        self.title = title
        self.titleSpan = titleSpan
        self.closingSequenceSpan = closingSequenceSpan
        self.idComment = idComment
        self.indentation = indentation
        self.span = span
        self.fullSpan = fullSpan
    }
}
