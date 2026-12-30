import IntertextCore

/// An org link: `[[target]]` or `[[target][label]]`.
public struct OrgLink: Sendable, Equatable {
    /// Verbatim target between `[[` and the following `]`, with the backslashes that escape
    /// brackets.
    public var target: String
    public var targetSpan: SourceSpan
    /// Description content. Empty for the `[[target]]` form.
    public var label: [OrgInline]
    public var labelSpan: SourceSpan?
    public var span: SourceSpan

    public init(target: String, targetSpan: SourceSpan, label: [OrgInline], labelSpan: SourceSpan?, span: SourceSpan) {
        self.target = target
        self.targetSpan = targetSpan
        self.label = label
        self.labelSpan = labelSpan
        self.span = span
    }
}
