import IntertextCore

/// One line of an ``OrgTable``.
public struct OrgTableRow: Sendable, Equatable {
    /// What a line of a table holds.
    public enum Content: Sendable, Equatable {
        /// A line starting with `|-`, whatever follows.
        case rule
        /// The cells between the bars. A line without a closing bar still ends its last cell.
        case cells([OrgTableCell])
    }

    public var content: Content
    /// Line content only.
    public var span: SourceSpan
    /// Line content plus its terminator.
    public var fullSpan: SourceSpan

    public init(content: Content, span: SourceSpan, fullSpan: SourceSpan) {
        self.content = content
        self.span = span
        self.fullSpan = fullSpan
    }
}
