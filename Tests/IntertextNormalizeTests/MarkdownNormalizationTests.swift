import IntertextCore
import IntertextMarkdown
import Testing

@testable import IntertextNormalize

struct MarkdownNormalizationTests {

    private func normalize(_ source: String) throws -> NormalizationResult {
        let tree = try MarkdownParser().parse(source)
        return Normalizer().normalize(markdown: tree)
    }

    @Test
    func headingNormalizesWithNoTodoOrTags() throws {
        let result = try self.normalize("# Title")
        guard case .heading(let heading) = result.document.blocks[0] else {
            Issue.record("expected .heading")
            return
        }
        #expect(heading.level == 1)
        #expect(heading.todoKeyword == nil)
        #expect(heading.tags.isEmpty == true)
        #expect(heading.title == [.text("Title")])
    }

    @Test
    func paragraphNormalizesToTextInline() throws {
        let result = try self.normalize("hello world")
        guard case .paragraph(let paragraph) = result.document.blocks[0] else {
            Issue.record("expected .paragraph")
            return
        }
        #expect(paragraph.inlines == [.text("hello world")])
    }

    @Test
    func fencedCodeBlockNormalizesWithStrippedBodyAndInfo() throws {
        let result = try self.normalize("```swift :extra\n  let x = 1\n```")
        guard case .codeBlock(let codeBlock) = result.document.blocks[0] else {
            Issue.record("expected .codeBlock")
            return
        }
        #expect(codeBlock.language == "swift")
        #expect(codeBlock.info == "swift :extra")
        #expect(codeBlock.text == "  let x = 1\n")
        #expect(result.diagnostics.isEmpty == true)
    }

    @Test
    func unterminatedFenceProducesWarningDiagnostic() throws {
        let result = try self.normalize("```swift\nlet x = 1")
        #expect(result.diagnostics.count == 1)
        #expect(result.diagnostics[0].severity == .warning)
        guard case .codeBlock(let codeBlock) = result.document.blocks[0] else {
            Issue.record("expected .codeBlock")
            return
        }
        #expect(codeBlock.text == "let x = 1")
    }

    @Test
    func fenceWithNoInfoStringHasNilInfo() throws {
        let result = try self.normalize("```\nbody\n```")
        guard case .codeBlock(let codeBlock) = result.document.blocks[0] else {
            Issue.record("expected .codeBlock")
            return
        }
        #expect(codeBlock.info == nil)
        #expect(codeBlock.language == nil)
    }

    @Test
    func unknownLineNormalizesToRawBlockWithNoDiagnostic() throws {
        let result = try self.normalize("> a quote")
        #expect(result.diagnostics.isEmpty == true)
        guard case .raw(let raw) = result.document.blocks[0] else {
            Issue.record("expected .raw")
            return
        }
        #expect(raw.format == .markdown)
        #expect(raw.text == "> a quote")
    }

    @Test
    func blankLinesProduceNoBlocks() throws {
        let result = try self.normalize("a\n\n\nb")
        #expect(result.document.blocks.count == 2)
    }

    @Test
    func linkWithNoLabelHasEmptyLabelNotSynthesizedText() throws {
        let result = try self.normalize("[](dest)")
        guard case .paragraph(let paragraph) = result.document.blocks[0] else {
            Issue.record("expected .paragraph")
            return
        }
        guard case .link(let link) = paragraph.inlines[0] else {
            Issue.record("expected .link")
            return
        }
        #expect(link.label.isEmpty == true)
        #expect(link.rawDestination == "dest")
    }

    @Test
    func linkWithSchemeResolvesToURLAndCarriesTitle() throws {
        let result = try self.normalize("[Example](https://example.com \"a title\")")
        guard case .paragraph(let paragraph) = result.document.blocks[0] else {
            Issue.record("expected .paragraph")
            return
        }
        guard case .link(let link) = paragraph.inlines[0] else {
            Issue.record("expected .link")
            return
        }
        #expect(link.destination?.scheme == "https")
        #expect(link.title == "a title")
    }

    @Test
    func linkWithoutSchemeDoesNotResolveToURL() throws {
        let result = try self.normalize("[Heading](*Heading)")
        guard case .paragraph(let paragraph) = result.document.blocks[0] else {
            Issue.record("expected .paragraph")
            return
        }
        guard case .link(let link) = paragraph.inlines[0] else {
            Issue.record("expected .link")
            return
        }
        #expect(link.destination == nil)
        #expect(link.rawDestination == "*Heading")
    }

    @Test
    func crlfLineEndingsAreNormalizedToLF() throws {
        let result = try self.normalize("```swift\r\nlet x = 1\r\nlet y = 2\r\n```")
        guard case .codeBlock(let codeBlock) = result.document.blocks[0] else {
            Issue.record("expected .codeBlock")
            return
        }
        #expect(codeBlock.text == "let x = 1\nlet y = 2\n")
    }

    @Test
    func multiLineParagraphSoftBreakStaysAsNewlineInText() throws {
        let result = try self.normalize("line one\nline two")
        guard case .paragraph(let paragraph) = result.document.blocks[0] else {
            Issue.record("expected .paragraph")
            return
        }
        #expect(paragraph.inlines == [.text("line one\nline two")])
    }

    @Test(arguments: [
        ("*em*", Inline.emphasis([.text("em")])),
        ("_em_", Inline.emphasis([.text("em")])),
        ("**strong**", Inline.strong([.text("strong")])),
        ("__strong__", Inline.strong([.text("strong")]))
    ])
    func eachEmphasisMarkerNormalizesToItsInlineCase(source: String, expected: Inline) throws {
        let result = try self.normalize(source)
        guard case .paragraph(let paragraph) = result.document.blocks[0] else {
            Issue.record("expected .paragraph")
            return
        }
        #expect(paragraph.inlines == [expected])
    }

    @Test
    func codeSpanNormalizesToCode() throws {
        let result = try self.normalize("`code`")
        guard case .paragraph(let paragraph) = result.document.blocks[0] else {
            Issue.record("expected .paragraph")
            return
        }
        #expect(paragraph.inlines == [.code("code")])
    }

    @Test
    func orderedListCapturesStartNumber() throws {
        let result = try self.normalize("5. five\n6. six")
        guard case .list(let list) = result.document.blocks[0] else {
            Issue.record("expected .list")
            return
        }
        #expect(list.kind == .ordered(start: 5))
        #expect(list.items.count == 2)
    }

    @Test
    func nestedListNormalizesToNestedListBlock() throws {
        let result = try self.normalize("- one\n  - nested\n- two")
        guard case .list(let list) = result.document.blocks[0] else {
            Issue.record("expected .list")
            return
        }
        #expect(list.items.count == 2)
        let firstItem = list.items[0]
        #expect(firstItem.blocks.count == 2)
        guard case .list(let nested) = firstItem.blocks[1] else {
            Issue.record("expected nested .list")
            return
        }
        #expect(nested.kind == .unordered)
        #expect(nested.items.count == 1)
    }

    @Test
    func looseListBlankLineBetweenItemsIsDropped() throws {
        let result = try self.normalize("- one\n\n- two")
        guard case .list(let list) = result.document.blocks[0] else {
            Issue.record("expected .list")
            return
        }
        #expect(list.items.count == 2)
        #expect(list.items[0].blocks.count == 1)
    }

    @Test
    func documentMetadataStaysEmpty() throws {
        let result = try self.normalize("# Title\n\nBody.")
        #expect(result.document.metadata == Metadata())
    }
}
