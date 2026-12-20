import IntertextCore

/// An org literal span: `~code~` or `=verbatim=`. Unlike `OrgEmphasis`, the
/// content is never re-parsed as inline nodes — org keeps both markers'
/// content byte-for-byte, so e.g. `~[[a][b]]~` never parses a link.
public struct OrgLiteral: Sendable, Equatable {
    public var marker: OrgLiteralMarker
    public var text: String
    /// The span of `text`, excluding both markers.
    public var contentSpan: SourceSpan
    /// The full span, including both markers.
    public var span: SourceSpan

    public init(marker: OrgLiteralMarker, text: String, contentSpan: SourceSpan, span: SourceSpan) {
        self.marker = marker
        self.text = text
        self.contentSpan = contentSpan
        self.span = span
    }
}
