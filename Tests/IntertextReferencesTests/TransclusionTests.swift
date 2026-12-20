import IntertextCore
import IntertextIndex
import Testing

@testable import IntertextReferences

struct TransclusionTests {

    @Test
    func defaultsLetTheStyleEngineDecide() {
        let transclusion = Transclusion(target: .unresolved(.notFound))
        #expect(transclusion.displayMode == nil)
        #expect(transclusion.selection == TransclusionSelection())
        #expect(transclusion.citation == nil)
        #expect(transclusion.span == nil)
    }

    @Test
    func explicitValuesAreRetained() {
        let span = SourceSpan(start: .start, end: .start)
        let citation = CitationStyle(label: "cite")
        let selection = TransclusionSelection(omitsHeadingLine: true, lines: 3 ... 5)
        let transclusion = Transclusion(target: .unresolved(.notFound), displayMode: .full, selection: selection, citation: citation, span: span)
        #expect(transclusion.displayMode == .full)
        #expect(transclusion.selection.lines == 3 ... 5)
        #expect(transclusion.citation == citation)
        #expect(transclusion.span == span)
    }

    @Test
    func displayModeCasesAreDistinct() {
        #expect(TransclusionDisplayMode.inline != TransclusionDisplayMode.blockQuote)
        #expect(TransclusionDisplayMode.excerpt(maxLength: 10) != TransclusionDisplayMode.excerpt(maxLength: nil))
        #expect(TransclusionDisplayMode.full == TransclusionDisplayMode.full)
    }

    @Test
    func citationStyleDefaultsToNilLabel() {
        #expect(CitationStyle().label == nil)
        #expect(CitationStyle(label: "a") != CitationStyle(label: "b"))
    }
}
