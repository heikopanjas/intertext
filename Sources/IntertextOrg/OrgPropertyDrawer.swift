import IntertextCore

/// A `:PROPERTIES:` … `:END:` drawer.
///
/// The parser recognizes one only where org gives it meaning: as the first non-blank lines of
/// the file (file-level properties), or directly after a heading or its planning line. Drawer
/// lines anywhere else stay unknown lines.
public struct OrgPropertyDrawer: Sendable, Equatable {
    /// The properties in source order. Repeated names are kept.
    public var properties: [OrgProperty]
    public var beginSpan: SourceSpan
    public var endSpan: SourceSpan
    /// From the `:PROPERTIES:` line's content through the `:END:` line's content.
    public var span: SourceSpan
    /// `span` plus the `:END:` line's terminator.
    public var fullSpan: SourceSpan

    public init(properties: [OrgProperty], beginSpan: SourceSpan, endSpan: SourceSpan, span: SourceSpan, fullSpan: SourceSpan) {
        self.properties = properties
        self.beginSpan = beginSpan
        self.endSpan = endSpan
        self.span = span
        self.fullSpan = fullSpan
    }
}
