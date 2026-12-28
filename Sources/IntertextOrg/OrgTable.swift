import IntertextCore

/// Consecutive lines that start with `|`.
public struct OrgTable: Sendable, Equatable {
    /// One row per line.
    public var rows: [OrgTableRow]
    /// From the start of the first line to the end of the last one's content.
    public var span: SourceSpan
    /// The lines with their terminators.
    public var fullSpan: SourceSpan

    public init(rows: [OrgTableRow], span: SourceSpan, fullSpan: SourceSpan) {
        self.rows = rows
        self.span = span
        self.fullSpan = fullSpan
    }
}
