import IntertextCore

/// A heading's planning line, such as `SCHEDULED: <2026-12-03 Thu>`, kept verbatim.
///
/// Recognized only on the line directly after a heading, when it starts with `SCHEDULED:`,
/// `DEADLINE:`, or `CLOSED:`. Timestamps aren't parsed yet.
public struct OrgPlanning: Sendable, Equatable {
    /// Verbatim line content, excluding its terminator.
    public var text: String
    public var span: SourceSpan
    public var fullSpan: SourceSpan

    public init(text: String, span: SourceSpan, fullSpan: SourceSpan) {
        self.text = text
        self.span = span
        self.fullSpan = fullSpan
    }
}
