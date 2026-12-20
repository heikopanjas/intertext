import IntertextCore

/// A single Markdown list item: its marker plus everything nested under
/// it — wrapped paragraph text and any nested sublists.
public struct MarkdownListItem: Sendable, Equatable {
    /// The marker token itself, e.g. `"-"` or `"3."`.
    public var markerSpan: SourceSpan
    /// Leading space count of the marker line.
    public var indent: Int
    /// The column item content starts at: `indent` + marker text length +
    /// the actual run of spaces following the marker.
    public var contentIndent: Int
    public var blocks: [MarkdownNode]
    public var span: SourceSpan
    public var fullSpan: SourceSpan

    public init(markerSpan: SourceSpan, indent: Int, contentIndent: Int, blocks: [MarkdownNode], span: SourceSpan, fullSpan: SourceSpan) {
        self.markerSpan = markerSpan
        self.indent = indent
        self.contentIndent = contentIndent
        self.blocks = blocks
        self.span = span
        self.fullSpan = fullSpan
    }
}
