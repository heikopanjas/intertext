import IntertextCode
import IntertextCore
import Testing

@testable import IntertextNormalize

/// Plain text and source code projections keep their source exactly.
struct VerbatimNormalizationTests {

    private static let swift = CodeLanguage(id: "swift", extensions: ["swift"], comment: CommentSyntax(prefix: "//"))

    private static let sources = [
        "",
        "\t indented\twith tabs\t\n",
        "a\n\n\n\nb\n",
        "trailing spaces   \nand more \n",
        "mixed\r\nline\rendings\n\r\n",
        "no final newline",
        "emoji 👩‍👩‍👧 and e\u{301}\n"
    ]

    @Test(arguments: Self.sources)
    func textRoundTripsExactly(source: String) throws {
        let result = Normalizer().normalize(text: source)
        guard case .verbatim(let block) = try #require(result.document.blocks.first) else {
            Issue.record("expected one verbatim block")
            return
        }
        #expect(result.document.blocks.count == 1)
        #expect(block.text == source)
        #expect(block.span?.end.utf8Offset == source.utf8.count)
        #expect(result.diagnostics.isEmpty == true)
        OriginVerifier(source).verify(result.document.blocks, result.origins)
    }

    @Test(arguments: Self.sources)
    func codeRoundTripsExactly(source: String) throws {
        let result = Normalizer().normalize(code: source, language: Self.swift)
        guard case .codeBlock(let block) = try #require(result.document.blocks.first) else {
            Issue.record("expected one code block")
            return
        }
        #expect(block.text == source)
        #expect(block.language == "swift")
        #expect(block.info == nil)
        OriginVerifier(source).verify(result.document.blocks, result.origins)
    }

    @Test
    func orgAndMarkdownMarkupInTextStaysVerbatim() {
        let source = "* Not a heading\n# Not either\n- [[x][not a link]] *not bold* [y](z.md)\n#+TRANSCLUDE: [[file:a.org]]\n"
        let result = Normalizer().normalize(text: source)
        #expect(result.document.blocks == [.verbatim(VerbatimBlock(text: source, span: result.document.blocks.first?.span))])
        #expect(result.document.id == nil)
    }

    @Test
    func aUsableMarkerIdentifiesTheCode() {
        let result = Normalizer().normalize(code: "#!/usr/bin/env swift\n// intertext-id: tool-1\nprint(1)\n", language: Self.swift)
        #expect(result.document.id == "tool-1")
        #expect(result.diagnostics.isEmpty == true)
    }

    @Test
    func anUnusableMarkerIsAnError() {
        let result = Normalizer().normalize(code: "// intertext-id: two words\n", language: Self.swift)
        #expect(result.document.id == nil)
        #expect(result.diagnostics.map(\.severity) == [.error])
        #expect(result.diagnostics.first?.span == SourceSpan(start: SourceLocation(utf8Offset: 17, line: 1, column: 18), end: SourceLocation(utf8Offset: 26, line: 1, column: 27)))
    }

    @Test
    func codeWithoutCommentsOrLanguageHasNoID() {
        let json = Normalizer().normalize(code: "// intertext-id: a\n", language: CodeLanguage(id: "json"))
        #expect(json.document.id == nil)
        let unknown = Normalizer().normalize(code: "// intertext-id: a\n", language: nil)
        #expect(unknown.document.id == nil)
        #expect(
            unknown.document.blocks.first.flatMap { block -> String? in
                if case .codeBlock(let code) = block {
                    return code.language
                }
                return "not code"
            } == nil)
    }
}
