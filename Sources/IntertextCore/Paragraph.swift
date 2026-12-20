/// A normalized paragraph.
public struct Paragraph: Sendable, Equatable {
    public var inlines: [Inline]
    /// org's `#+NAME:` label, a local anchor for `::name` links. `nil` when absent.
    public var name: String?
    /// The block's stable fragment ID (org `#+ATTR_INTERTEXT: :id`, Markdown `<!-- id: … -->`).
    /// `nil` when absent or unusable.
    public var id: String?
    public var span: SourceSpan?

    public init(inlines: [Inline], name: String? = nil, id: String? = nil, span: SourceSpan? = nil) {
        self.inlines = inlines
        self.name = name
        self.id = id
        self.span = span
    }
}
