/// One row of a ``Table``.
public struct TableRow: Sendable, Equatable {
    /// What a row holds.
    public enum Content: Sendable, Equatable {
        /// A horizontal line, such as org's `|---+---|`.
        case rule
        /// The row's cells. Rows of one table may have different numbers of them.
        case cells([TableCell])
    }

    public var content: Content
    public var span: SourceSpan?

    public init(_ content: Content, span: SourceSpan? = nil) {
        self.content = content
        self.span = span
    }

    /// The row's cells; empty for a rule.
    public var cells: [TableCell] {
        guard case .cells(let cells) = self.content else {
            return []
        }
        return cells
    }
}
