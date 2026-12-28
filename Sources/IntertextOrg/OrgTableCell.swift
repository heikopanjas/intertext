import IntertextCore

/// One cell of an ``OrgTableRow``.
public struct OrgTableCell: Sendable, Equatable {
    /// The cell's content; empty for an empty cell. A bar always ends a cell, also inside a link or code, as in org, where
    /// `\vert` stands for one.
    public var inlines: [OrgInline]
    /// The content without the spaces around it.
    public var span: SourceSpan

    public init(inlines: [OrgInline], span: SourceSpan) {
        self.inlines = inlines
        self.span = span
    }
}
