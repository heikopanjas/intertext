import IntertextCode
import IntertextCore
import IntertextStyle
import Testing

@testable import IntertextPresentation

/// Plain text and source code documents are presented exactly as written.
struct PresentationVerbatimTests {

    @Test
    func textIsOneVerbatimBlockMappedByteForByte() {
        let source = "# not a heading\r\n\ttab  \r\n\n*x*"
        let theme = Theme(rules: [StyleRule(selector: .verbatim, textStyle: TextStyleOverrides(fontFamily: "Plain"))])
        let snapshot = PresentationFixture.snapshot(source, format: .text, analyzer: DocumentAnalyzer(theme: theme))
        #expect(snapshot.blocks.map(\.kind) == [.verbatim])
        #expect(snapshot.blocks.first?.text == source)
        #expect(snapshot.blocks.first?.textStyle.fontFamily == "Plain")
        #expect(snapshot.blocks.first?.runs.first?.decorations == [])
        for offset in 0 ... source.utf8.count {
            #expect(snapshot.sourceOffset(at: PresentationPosition(block: 0, offset: offset)) == offset)
        }
    }

    @Test
    func emptyTextStillHasABlockForTheCaret() {
        let snapshot = PresentationFixture.snapshot("", format: .text)
        #expect(snapshot.blocks.map(\.text) == [""])
        #expect(snapshot.blocks.first?.source == 0 ..< 0)
    }

    @Test
    func codeIsOneCodeBlockInItsLanguage() {
        let source = "#!/usr/bin/env swift\r\n// intertext-id: tool\r\nprint(1)\r\n"
        let snapshot = PresentationFixture.snapshot(source, format: .code, language: "swift")
        #expect(snapshot.blocks.map(\.kind) == [.codeBlock(language: "swift")])
        #expect(snapshot.blocks.first?.text == source)
        #expect(snapshot.content.id == "tool")
        #expect(snapshot.sourceOffset(at: PresentationPosition(block: 0, offset: 21)) == 21)
    }

    @Test
    func unusableMarkersAreDiagnosedAndUnknownLanguagesStillShow() {
        let bad = PresentationFixture.snapshot("// intertext-id: a b\n", format: .code, language: "swift")
        #expect(bad.diagnostics.map(\.severity) == [.error])
        let unknown = PresentationFixture.snapshot("+++\n", format: .code, language: "brainfun")
        #expect(unknown.blocks.map(\.kind) == [.codeBlock(language: "brainfun")])
        let unnamed = PresentationFixture.snapshot("x\n", format: .code)
        #expect(unnamed.blocks.map(\.kind) == [.codeBlock(language: nil)])
    }

    @Test
    func callersCanAddLanguages() {
        var languages = LanguageTable()
        languages.languages.append(CodeLanguage(id: "brainfun", comment: CommentSyntax(prefix: ";")))
        let snapshot = PresentationFixture.snapshot("; intertext-id: bf\n+++\n", format: .code, language: "brainfun", analyzer: DocumentAnalyzer(languages: languages))
        #expect(snapshot.content.id == "bf")
    }
}
