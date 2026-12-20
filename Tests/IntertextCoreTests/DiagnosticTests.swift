import Testing

@testable import IntertextCore

struct DiagnosticTests {

    @Test
    func defaultsToNoSpan() {
        let diagnostic = Diagnostic(severity: .warning, message: "oops")
        #expect(diagnostic.span == nil)
    }

    @Test
    func retainsExplicitSpan() {
        let span = SourceSpan(start: .start, end: .start)
        let diagnostic = Diagnostic(severity: .error, message: "oops", span: span)
        #expect(diagnostic.span == span)
    }

    @Test
    func equatableComparesAllFields() {
        let a = Diagnostic(severity: .note, message: "a")
        let b = Diagnostic(severity: .note, message: "a")
        let c = Diagnostic(severity: .note, message: "b")
        #expect(a == b)
        #expect(a != c)
    }

    @Test
    func severityCasesAreDistinct() {
        #expect(DiagnosticSeverity.note != DiagnosticSeverity.warning)
        #expect(DiagnosticSeverity.warning != DiagnosticSeverity.error)
        #expect(DiagnosticSeverity.note == DiagnosticSeverity.note)
    }
}
