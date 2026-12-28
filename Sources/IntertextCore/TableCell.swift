/// One cell of a ``TableRow``.
public struct TableCell: Sendable, Equatable {
    /// The cell's content; empty for an empty cell.
    public var inlines: [Inline]
    /// The content's span, without the spaces around it.
    public var span: SourceSpan?

    public init(inlines: [Inline], span: SourceSpan? = nil) {
        self.inlines = inlines
        self.span = span
    }
}
