import IntertextCore

/// YAML front matter: a `---` line at the very start of the file, closed by `---` or `...`.
///
/// Intertext reads a flat YAML subset (see ``MarkdownFrontMatterEntry``); everything else stays
/// byte-exact here and out of the document's metadata.
public struct MarkdownFrontMatter: Sendable, Equatable {
    public var entries: [MarkdownFrontMatterEntry]
    /// Top-level lines that are neither an entry, a comment, nor blank, such as a list item.
    public var unrecognizedLineSpans: [SourceSpan]
    public var openingSpan: SourceSpan
    public var closingSpan: SourceSpan
    /// From the opening line's content through the closing line's content.
    public var span: SourceSpan
    /// `span` plus the closing line's terminator.
    public var fullSpan: SourceSpan

    public init(
        entries: [MarkdownFrontMatterEntry],
        unrecognizedLineSpans: [SourceSpan] = [],
        openingSpan: SourceSpan,
        closingSpan: SourceSpan,
        span: SourceSpan,
        fullSpan: SourceSpan
    ) {
        self.entries = entries
        self.unrecognizedLineSpans = unrecognizedLineSpans
        self.openingSpan = openingSpan
        self.closingSpan = closingSpan
        self.span = span
        self.fullSpan = fullSpan
    }
}
