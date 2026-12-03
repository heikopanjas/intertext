/// A problem an analysis reports over a source range, such as a compiler error.
public struct AnalysisDiagnostic: Sendable, Hashable {
    /// The UTF-8 range the diagnostic covers.
    public var range: Range<Int>
    public var severity: DiagnosticSeverity
    public var message: String
    /// The analysis's own code for the problem, if any.
    public var code: String?
    /// What reported it, such as a language server's name.
    public var source: String?

    public init(range: Range<Int>, severity: DiagnosticSeverity, message: String, code: String? = nil, source: String? = nil) {
        self.range = range
        self.severity = severity
        self.message = message
        self.code = code
        self.source = source
    }
}
