import Foundation
import IntertextCore
import Testing

/// Revision-bound annotations: late answers never replace newer ones.
struct AnnotationTrackerTests {

    private static let uri = URL(fileURLWithPath: "/src/a.swift")

    private static let outline = SymbolOutline.hierarchical([
        DocumentSymbol(
            name: "A", detail: "struct A", kind: .struct, range: 0 ..< 20, selectionRange: 7 ..< 8,
            children: [DocumentSymbol(name: "run()", kind: .method, range: 10 ..< 18, selectionRange: 15 ..< 18)])
    ])
    private static let flat = SymbolOutline.flat([SymbolInformation(name: "run()", kind: .method, range: 10 ..< 18, containerName: "A")])
    private static let tokens = [TokenClassification(range: 0 ..< 6, type: "keyword", modifiers: ["declaration"])]
    private static let diagnostics = [AnalysisDiagnostic(range: 3 ..< 4, severity: .error, message: "bad", code: "E1", source: "fake")]

    private func annotations(_ revision: Int, symbols: SymbolOutline? = nil, tokens: [TokenClassification]? = nil, diagnostics: [AnalysisDiagnostic]? = nil) -> SourceAnnotations {
        return SourceAnnotations(document: Self.uri, revision: SourceRevision(revision), symbols: symbols, tokens: tokens, diagnostics: diagnostics)
    }

    @Test
    func nothingIsAvailableAtFirst() {
        let tracker = AnnotationTracker(document: Self.uri)
        #expect(AnnotationKind.allCases.map(tracker.status(of:)) == [.unavailable, .unavailable, .unavailable])
        #expect(tracker.revision(of: .symbols) == nil)
        #expect(tracker.sourceRevision == nil)
    }

    @Test
    func kindsAreReplacedOnlyWhenTheAnswerContainsThem() {
        var tracker = AnnotationTracker(document: Self.uri)
        let replaced = tracker.offer(self.annotations(1, symbols: Self.outline, tokens: Self.tokens))
        #expect(replaced == [.symbols, .tokens])
        #expect(tracker.symbols == Self.outline)
        #expect(tracker.tokens == Self.tokens)
        #expect(tracker.diagnostics == nil)
        #expect(tracker.status(of: .symbols) == .current)
        #expect(tracker.status(of: .diagnostics) == .unavailable)

        let diagnosed = tracker.offer(self.annotations(2, diagnostics: Self.diagnostics))
        #expect(diagnosed == [.diagnostics])
        #expect(tracker.status(of: .diagnostics) == .current)
        #expect(tracker.status(of: .symbols) == .stale(SourceRevision(1)))
        #expect(tracker.revision(of: .tokens) == SourceRevision(1))
    }

    @Test
    func lateAnswersForOlderRevisionsAreRejected() {
        var tracker = AnnotationTracker(document: Self.uri)
        _ = tracker.offer(self.annotations(3, symbols: Self.outline))
        let late = tracker.offer(self.annotations(2, symbols: Self.flat, tokens: Self.tokens))
        #expect(late == [.tokens])
        #expect(tracker.symbols == Self.outline)
        #expect(tracker.status(of: .tokens) == .stale(SourceRevision(2)))
        #expect(tracker.sourceRevision == SourceRevision(3))
    }

    @Test
    func anAnswerForTheSameRevisionReplacesTheHeldOne() {
        var tracker = AnnotationTracker(document: Self.uri)
        _ = tracker.offer(self.annotations(1, diagnostics: Self.diagnostics))
        let again = tracker.offer(self.annotations(1, diagnostics: []))
        #expect(again == [.diagnostics])
        #expect(tracker.diagnostics == [])
    }

    @Test
    func editsMakeAnnotationsStale() {
        var tracker = AnnotationTracker(document: Self.uri)
        _ = tracker.offer(self.annotations(1, symbols: Self.flat))
        tracker.sourceChanged(to: SourceRevision(4))
        tracker.sourceChanged(to: SourceRevision(2))
        #expect(tracker.sourceRevision == SourceRevision(4))
        #expect(tracker.status(of: .symbols) == .stale(SourceRevision(1)))
    }

    @Test
    func answersForOtherDocumentsAreIgnored() {
        var tracker = AnnotationTracker(document: Self.uri)
        let other = SourceAnnotations(document: URL(fileURLWithPath: "/src/b.swift"), revision: SourceRevision(1), symbols: Self.flat)
        #expect(tracker.offer(other).isEmpty == true)
        #expect(tracker.symbols == nil)
        #expect(tracker.sourceRevision == nil)
    }
}
