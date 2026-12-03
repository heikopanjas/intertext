/// A normalized paragraph.
public struct Paragraph: Sendable, Equatable {
    public var inlines: [Inline]
    /// org's `#+NAME:` label, a local anchor for `::name` links. `nil` when absent.
    public var name: String?
    public var span: SourceSpan?

    public init(inlines: [Inline], name: String? = nil, span: SourceSpan? = nil) {
        self.inlines = inlines
        self.name = name
        self.span = span
    }
}
