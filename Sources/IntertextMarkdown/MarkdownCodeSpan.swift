import IntertextCore

/// A Markdown inline code span: `` `code` ``, delimited by a backtick fence
/// of any length. The content is kept byte-for-byte, with no leading/
/// trailing-space stripping — consistent with the simplified approach taken
/// for emphasis, rather than implementing CommonMark's conditional rule.
public struct MarkdownCodeSpan: Sendable, Equatable {
    public var text: String
    /// The span of `text`, excluding both backtick fences.
    public var contentSpan: SourceSpan
    /// The full span, including both backtick fences.
    public var span: SourceSpan

    public init(text: String, contentSpan: SourceSpan, span: SourceSpan) {
        self.text = text
        self.contentSpan = contentSpan
        self.span = span
    }
}
