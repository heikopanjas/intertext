import IntertextCore

/// A line holding only an ID comment, which gives the block directly below it its ID.
public struct MarkdownIDLine: Sendable, Equatable {
    public var comment: MarkdownIDComment
    public var span: SourceSpan
    public var fullSpan: SourceSpan

    public init(comment: MarkdownIDComment, span: SourceSpan, fullSpan: SourceSpan) {
        self.comment = comment
        self.span = span
        self.fullSpan = fullSpan
    }
}
