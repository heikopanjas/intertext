import IntertextCore

/// An org emphasis span: `*bold*`, `/italic/`, `_underline_`, or `+strikethrough+`.
/// Unlike `OrgLiteral`, the content between the markers is itself parsed as
/// inline nodes, so emphasis can nest and can contain links.
public struct OrgEmphasis: Sendable, Equatable {
    public var marker: OrgEmphasisMarker
    public var children: [OrgInline]
    /// The span of `children`, excluding both markers.
    public var contentSpan: SourceSpan
    /// The full span, including both markers.
    public var span: SourceSpan

    public init(marker: OrgEmphasisMarker, children: [OrgInline], contentSpan: SourceSpan, span: SourceSpan) {
        self.marker = marker
        self.children = children
        self.contentSpan = contentSpan
        self.span = span
    }
}
