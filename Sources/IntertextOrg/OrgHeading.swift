import IntertextCore

/// An org heading: a `*` run, an optional TODO keyword, a title, and optional trailing tags.
public struct OrgHeading: Sendable, Equatable {
    /// Number of leading `*` characters.
    public var level: Int
    /// Span of the `*` run.
    public var markerSpan: SourceSpan
    /// A recognized workflow keyword such as `TODO`, verbatim.
    public var todoKeyword: String?
    public var todoKeywordSpan: SourceSpan?
    public var title: [OrgInline]
    /// Covers the title text only; zero-width when the title is empty.
    public var titleSpan: SourceSpan
    /// Tag names without the surrounding colons, in source order.
    public var tags: [String]
    /// Covers the whole `:a:b:` run, when present.
    public var tagsSpan: SourceSpan?
    /// A statistics cookie as the first or last word of the title, outside `title`.
    public var progress: ProgressCookie?
    /// The planning line directly after the heading line, when present.
    public var planning: OrgPlanning?
    /// The property drawer directly after the heading line or its planning line, when present.
    public var propertyDrawer: OrgPropertyDrawer?
    /// The heading line's content only.
    public var span: SourceSpan
    /// Every line the heading owns, with terminators: the heading line, then its planning line
    /// and property drawer when present.
    public var fullSpan: SourceSpan

    public init(
        level: Int,
        markerSpan: SourceSpan,
        todoKeyword: String? = nil,
        todoKeywordSpan: SourceSpan? = nil,
        title: [OrgInline],
        titleSpan: SourceSpan,
        tags: [String] = [],
        tagsSpan: SourceSpan? = nil,
        progress: ProgressCookie? = nil,
        planning: OrgPlanning? = nil,
        propertyDrawer: OrgPropertyDrawer? = nil,
        span: SourceSpan,
        fullSpan: SourceSpan
    ) {
        self.level = level
        self.markerSpan = markerSpan
        self.todoKeyword = todoKeyword
        self.todoKeywordSpan = todoKeywordSpan
        self.title = title
        self.titleSpan = titleSpan
        self.tags = tags
        self.tagsSpan = tagsSpan
        self.progress = progress
        self.planning = planning
        self.propertyDrawer = propertyDrawer
        self.span = span
        self.fullSpan = fullSpan
    }
}
