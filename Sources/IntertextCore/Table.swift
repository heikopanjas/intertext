/// A table: rows of cells with inline content, and rules between them.
public struct Table: Sendable, Equatable {
    public var rows: [TableRow]
    public var span: SourceSpan?

    public init(rows: [TableRow], span: SourceSpan? = nil) {
        self.rows = rows
        self.span = span
    }
}
