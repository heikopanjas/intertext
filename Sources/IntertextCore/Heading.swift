/// A normalized heading with explicit level and inline title content.
public struct Heading: Sendable, Equatable {
    public var level: Int
    public var title: [Inline]
    /// A source-format workflow keyword such as org's `TODO` or `DONE`. `nil` when absent
    /// or not applicable to the source format.
    public var todoKeyword: String?
    /// Format-specific tags attached to the heading, without their delimiters, in source order.
    public var tags: [String]
    /// The heading's stable ID from its source (org heading `:ID:` property, Markdown trailing
    /// `<!-- id: … -->` comment). `nil` when absent or unusable.
    public var id: String?
    /// org's `CUSTOM_ID` property, a local anchor for `::#name` links. `nil` when absent.
    public var customID: String?
    /// org's statistics cookie at the start or end of the title, which is not part of
    /// `title`; `nil` when absent.
    public var progress: ProgressCookie?
    public var span: SourceSpan?

    public init(
        level: Int,
        title: [Inline],
        todoKeyword: String? = nil,
        tags: [String] = [],
        id: String? = nil,
        customID: String? = nil,
        progress: ProgressCookie? = nil,
        span: SourceSpan? = nil
    ) {
        self.level = level
        self.title = title
        self.todoKeyword = todoKeyword
        self.tags = tags
        self.id = id
        self.customID = customID
        self.progress = progress
        self.span = span
    }
}
