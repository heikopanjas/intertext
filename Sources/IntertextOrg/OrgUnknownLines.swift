import IntertextCore

/// A single physical line recognized as an out-of-scope org construct (list item, table
/// row, drawer, other `#+KEYWORD:` line, comment) and retained verbatim.
public struct OrgUnknownLines: Sendable, Equatable {
    /// Verbatim source of the line, excluding its terminator.
    public var text: String
    public var span: SourceSpan
    public var fullSpan: SourceSpan

    public init(text: String, span: SourceSpan, fullSpan: SourceSpan) {
        self.text = text
        self.span = span
        self.fullSpan = fullSpan
    }
}
