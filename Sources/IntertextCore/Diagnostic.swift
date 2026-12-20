/// A diagnostic produced while parsing, normalizing, indexing, or rendering a document.
public struct Diagnostic: Sendable, Equatable {
    public var severity: DiagnosticSeverity
    public var message: String
    public var span: SourceSpan?

    public init(severity: DiagnosticSeverity, message: String, span: SourceSpan? = nil) {
        self.severity = severity
        self.message = message
        self.span = span
    }
}
