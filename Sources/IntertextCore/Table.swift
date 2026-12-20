/// A normalized table placeholder for future richer table semantics.
public struct Table: Sendable, Equatable {
    public var rows: [[String]]
    public var span: SourceSpan?

    public init(rows: [[String]], span: SourceSpan? = nil) {
        self.rows = rows
        self.span = span
    }
}
