import IntertextCore
import Testing

@testable import IntertextOrg

struct OrgBlockParserTests {

    private func parse(_ source: String, configuration: OrgParserConfiguration = .default) -> [OrgNode] {
        return OrgBlockParser(configuration: configuration).parse(source)
    }

    // MARK: - Blank lines

    @Test
    func emptySourceProducesNoNodes() {
        #expect(self.parse("").isEmpty == true)
    }

    @Test
    func blankLinesBetweenParagraphsBecomeOneBlankNode() {
        let nodes = self.parse("a\n\n\nb")
        #expect(nodes.count == 3)
        guard case .blank(let blank) = nodes[1] else {
            Issue.record("expected .blank")
            return
        }
        #expect(blank.lineCount == 2)
    }

    // MARK: - Headings

    @Test
    func simpleHeadingHasLevelAndTitle() {
        let nodes = self.parse("* Title")
        #expect(nodes.count == 1)
        guard case .heading(let heading) = nodes[0] else {
            Issue.record("expected .heading")
            return
        }
        #expect(heading.level == 1)
        #expect(heading.title == [.text(OrgText(text: "Title", span: heading.titleSpan))])
        #expect(heading.todoKeyword == nil)
        #expect(heading.tags.isEmpty == true)
    }

    @Test
    func headingLevelCountsStars() {
        let nodes = self.parse("*** Deep")
        guard case .heading(let heading) = nodes[0] else {
            Issue.record("expected .heading")
            return
        }
        #expect(heading.level == 3)
    }

    @Test
    func starAtColumnOneWithoutSpaceIsNotAHeading() {
        // R6: `*bold*` at line start is a paragraph, not a heading.
        let nodes = self.parse("*bold*")
        #expect(nodes.count == 1)
        guard case .paragraph = nodes[0] else {
            Issue.record("expected .paragraph")
            return
        }
    }

    @Test
    func todoKeywordWithNoTitleYieldsEmptyTitle() {
        // R6/R7: `* TODO` with nothing after gives an empty title with the keyword set.
        let nodes = self.parse("* TODO")
        guard case .heading(let heading) = nodes[0] else {
            Issue.record("expected .heading")
            return
        }
        #expect(heading.todoKeyword == "TODO")
        #expect(heading.title.isEmpty == true)
    }

    @Test
    func unconfiguredCapitalizedWordIsNotATodoKeyword() {
        // R7: an arbitrary leading ALL-CAPS word is not a keyword.
        let nodes = self.parse("* API design")
        guard case .heading(let heading) = nodes[0] else {
            Issue.record("expected .heading")
            return
        }
        #expect(heading.todoKeyword == nil)
        #expect(heading.title == [.text(OrgText(text: "API design", span: heading.titleSpan))])
    }

    @Test
    func customTodoKeywordsAreRespected() {
        let configuration = OrgParserConfiguration(todoKeywords: ["WAITING"])
        let nodes = self.parse("* WAITING on review", configuration: configuration)
        guard case .heading(let heading) = nodes[0] else {
            Issue.record("expected .heading")
            return
        }
        #expect(heading.todoKeyword == "WAITING")
        #expect(heading.title == [.text(OrgText(text: "on review", span: heading.titleSpan))])
    }

    @Test
    func colonInTitleDoesNotParseAsTags() {
        // R8: `* Note: something` must not parse tags.
        let nodes = self.parse("* Note: something")
        guard case .heading(let heading) = nodes[0] else {
            Issue.record("expected .heading")
            return
        }
        #expect(heading.tags.isEmpty == true)
        #expect(heading.title == [.text(OrgText(text: "Note: something", span: heading.titleSpan))])
    }

    @Test
    func trailingTagsAreParsedSeparatelyFromTitle() throws {
        // R8: exactly one tag, title excludes it. The title itself contains
        // a real link, parsed by the inline parser.
        let nodes = self.parse("* See [[file:a.org][A]] :ref:")
        guard case .heading(let heading) = nodes[0] else {
            Issue.record("expected .heading")
            return
        }
        #expect(heading.tags == ["ref"])
        #expect(heading.title.count == 2)
        guard case .text(let text) = heading.title[0] else {
            Issue.record("expected leading .text")
            return
        }
        #expect(text.text == "See ")
        guard case .link(let link) = heading.title[1] else {
            Issue.record("expected .link")
            return
        }
        #expect(link.target == "file:a.org")
        let labelSpan = try #require(link.labelSpan)
        #expect(link.label == [.text(OrgText(text: "A", span: labelSpan))])
    }

    @Test
    func multipleTagsAreParsedInOrder() {
        let nodes = self.parse("* TODO Ship it :work:urgent:")
        guard case .heading(let heading) = nodes[0] else {
            Issue.record("expected .heading")
            return
        }
        #expect(heading.todoKeyword == "TODO")
        #expect(heading.tags == ["work", "urgent"])
        #expect(heading.title == [.text(OrgText(text: "Ship it", span: heading.titleSpan))])
    }

    @Test
    func tagsOnlyHeadingHasEmptyTitle() {
        let nodes = self.parse("* :onlytag:")
        guard case .heading(let heading) = nodes[0] else {
            Issue.record("expected .heading")
            return
        }
        #expect(heading.tags == ["onlytag"])
        #expect(heading.title.isEmpty == true)
    }

    @Test
    func malformedTagsRunIsTreatedAsTitleText() {
        let nodes = self.parse("* Title ::")
        guard case .heading(let heading) = nodes[0] else {
            Issue.record("expected .heading")
            return
        }
        #expect(heading.tags.isEmpty == true)
        #expect(heading.title == [.text(OrgText(text: "Title ::", span: heading.titleSpan))])
    }

    @Test
    func trailingSpacesAfterTitleAreIncludedButDoNotPreventEndOfLine() {
        let nodes = self.parse("* Title  ")
        guard case .heading(let heading) = nodes[0] else {
            Issue.record("expected .heading")
            return
        }
        #expect(heading.tags.isEmpty == true)
        #expect(heading.title == [.text(OrgText(text: "Title  ", span: heading.titleSpan))])
    }

    @Test
    func tagsRunWithEmptySegmentIsInvalid() {
        let nodes = self.parse("* Title :a::b:")
        guard case .heading(let heading) = nodes[0] else {
            Issue.record("expected .heading")
            return
        }
        #expect(heading.tags.isEmpty == true)
        #expect(heading.title == [.text(OrgText(text: "Title :a::b:", span: heading.titleSpan))])
    }

    @Test
    func tagCharsetAllowsLettersDigitsUnderscoreAtHashPercent() {
        let nodes = self.parse("* Title :a1_b@c#d%e:")
        guard case .heading(let heading) = nodes[0] else {
            Issue.record("expected .heading")
            return
        }
        #expect(heading.tags == ["a1_b@c#d%e"])
    }

    @Test
    func tagWithDisallowedCharacterIsInvalid() {
        let nodes = self.parse("* Title :bad!tag:")
        guard case .heading(let heading) = nodes[0] else {
            Issue.record("expected .heading")
            return
        }
        #expect(heading.tags.isEmpty == true)
        #expect(heading.title == [.text(OrgText(text: "Title :bad!tag:", span: heading.titleSpan))])
    }

    @Test
    func emptyHeadingWithNoSpaceHasNoTitle() {
        let nodes = self.parse("**")
        guard case .heading(let heading) = nodes[0] else {
            Issue.record("expected .heading")
            return
        }
        #expect(heading.level == 2)
        #expect(heading.title.isEmpty == true)
        #expect(heading.todoKeyword == nil)
    }

    // MARK: - Paragraphs

    @Test
    func singleLineParagraph() {
        let nodes = self.parse("hello world")
        guard case .paragraph(let paragraph) = nodes[0] else {
            Issue.record("expected .paragraph")
            return
        }
        #expect(paragraph.inlines == [.text(OrgText(text: "hello world", span: paragraph.span))])
    }

    @Test
    func multiLineParagraphPreservesInteriorNewline() {
        let nodes = self.parse("line one\nline two")
        #expect(nodes.count == 1)
        guard case .paragraph(let paragraph) = nodes[0] else {
            Issue.record("expected .paragraph")
            return
        }
        #expect(paragraph.inlines == [.text(OrgText(text: "line one\nline two", span: paragraph.span))])
    }

    @Test
    func paragraphStopsBeforeHeading() {
        let nodes = self.parse("text\n* Heading")
        #expect(nodes.count == 2)
        guard case .paragraph = nodes[0] else {
            Issue.record("expected .paragraph")
            return
        }
        guard case .heading = nodes[1] else {
            Issue.record("expected .heading")
            return
        }
    }

    // MARK: - Source blocks

    @Test
    func sourceBlockCapturesLanguageAndBody() {
        let nodes = self.parse("#+BEGIN_SRC swift\nlet x = 1\n#+END_SRC")
        #expect(nodes.count == 1)
        guard case .sourceBlock(let block) = nodes[0] else {
            Issue.record("expected .sourceBlock")
            return
        }
        #expect(block.language == "swift")
        #expect(block.headerArguments == "swift")
        #expect(block.body == "let x = 1\n")
        #expect(block.endSpan != nil)
    }

    @Test
    func sourceBlockIsCaseInsensitive() {
        let nodes = self.parse("#+begin_src js\nconsole.log(1)\n#+end_src")
        guard case .sourceBlock(let block) = nodes[0] else {
            Issue.record("expected .sourceBlock")
            return
        }
        #expect(block.language == "js")
    }

    @Test
    func sourceBlockWithHeaderArgumentsExposesFullInfoString() {
        let nodes = self.parse("#+BEGIN_SRC swift :results none\nlet x = 1\n#+END_SRC")
        guard case .sourceBlock(let block) = nodes[0] else {
            Issue.record("expected .sourceBlock")
            return
        }
        #expect(block.headerArguments == "swift :results none")
        #expect(block.language == "swift")
    }

    @Test
    func sourceBlockWithNoHeaderArgumentsHasNilLanguage() {
        let nodes = self.parse("#+BEGIN_SRC\nbody\n#+END_SRC")
        guard case .sourceBlock(let block) = nodes[0] else {
            Issue.record("expected .sourceBlock")
            return
        }
        #expect(block.headerArguments == "")
        #expect(block.headerArgumentsSpan == nil)
        #expect(block.language == nil)
    }

    @Test
    func unterminatedSourceBlockHasNilEndSpanAndConsumesRestOfFile() {
        let nodes = self.parse("#+BEGIN_SRC swift\nlet x = 1\nlet y = 2")
        #expect(nodes.count == 1)
        guard case .sourceBlock(let block) = nodes[0] else {
            Issue.record("expected .sourceBlock")
            return
        }
        #expect(block.endSpan == nil)
        #expect(block.body == "let x = 1\nlet y = 2")
    }

    @Test
    func sourceBlockStrippedBodyRemovesOpeningIndentation() {
        let nodes = self.parse("  #+BEGIN_SRC swift\n  let x = 1\n  let y = 2\n  #+END_SRC")
        guard case .sourceBlock(let block) = nodes[0] else {
            Issue.record("expected .sourceBlock")
            return
        }
        #expect(block.indentation == 2)
        #expect(block.strippedBody == "let x = 1\nlet y = 2\n")
    }

    @Test
    func sourceBlockStrippedBodyHandlesShortLinesGracefully() {
        let nodes = self.parse("    #+BEGIN_SRC swift\n  short\n#+END_SRC")
        guard case .sourceBlock(let block) = nodes[0] else {
            Issue.record("expected .sourceBlock")
            return
        }
        #expect(block.indentation == 4)
        #expect(block.strippedBody == "short\n")
    }

    @Test
    func sourceBlockZeroIndentationReturnsBodyUnchanged() {
        let nodes = self.parse("#+BEGIN_SRC swift\nlet x = 1\n#+END_SRC")
        guard case .sourceBlock(let block) = nodes[0] else {
            Issue.record("expected .sourceBlock")
            return
        }
        #expect(block.indentation == 0)
        #expect(block.strippedBody == block.body)
    }

    @Test
    func endSrcWithTrailingSpaceStillTerminatesTheBlock() {
        let nodes = self.parse("#+BEGIN_SRC swift\nbody\n#+END_SRC  ")
        guard case .sourceBlock(let block) = nodes[0] else {
            Issue.record("expected .sourceBlock")
            return
        }
        #expect(block.endSpan != nil)
        #expect(block.body == "body\n")
    }

    @Test
    func endSrcWithTrailingCharactersIsNotAnEndMarker() {
        let nodes = self.parse("#+BEGIN_SRC swift\n#+END_SRCX\n#+END_SRC")
        guard case .sourceBlock(let block) = nodes[0] else {
            Issue.record("expected .sourceBlock")
            return
        }
        #expect(block.body == "#+END_SRCX\n")
    }

    @Test
    func sourceBlockWithNoBodyAndNoEndMarkerFallsBackToBeginSpan() {
        let nodes = self.parse("#+BEGIN_SRC swift")
        #expect(nodes.count == 1)
        guard case .sourceBlock(let block) = nodes[0] else {
            Issue.record("expected .sourceBlock")
            return
        }
        #expect(block.endSpan == nil)
        #expect(block.body == "")
        #expect(block.span.end == block.beginSpan.end)
        #expect(block.fullSpan.end == block.beginSpan.end)
    }

    @Test
    func emptySourceBlockHasNilBodySpan() {
        let nodes = self.parse("#+BEGIN_SRC\n#+END_SRC")
        guard case .sourceBlock(let block) = nodes[0] else {
            Issue.record("expected .sourceBlock")
            return
        }
        #expect(block.bodySpan == nil)
        #expect(block.body == "")
    }

    // MARK: - Unknown (out-of-scope) lines

    @Test
    func unorderedListMarkersBecomeListNodes() {
        for (source, marker) in [("- item", Character("-")), ("+ item", Character("+"))] {
            let nodes = self.parse(source)
            guard case .list(let list) = nodes[0] else {
                Issue.record("expected .list for \(source)")
                continue
            }
            #expect(list.kind == .unordered(marker: marker))
            #expect(list.items.count == 1)
        }
    }

    @Test
    func orderedListMarkersBecomeListNodes() {
        for (source, delimiter, start) in [("1. item", Character("."), 1), ("2) item", Character(")"), 2)] {
            let nodes = self.parse(source)
            guard case .list(let list) = nodes[0] else {
                Issue.record("expected .list for \(source)")
                continue
            }
            #expect(list.kind == .ordered(delimiter: delimiter, start: start))
            #expect(list.items.count == 1)
        }
    }

    @Test
    func hyphenNotFollowedBySpaceIsNotAListMarker() {
        let nodes = self.parse("-not-a-list")
        guard case .paragraph = nodes[0] else {
            Issue.record("expected .paragraph")
            return
        }
    }

    @Test
    func digitsNotFollowedByMarkerAreParagraph() {
        let nodes = self.parse("2026 was a year")
        guard case .paragraph = nodes[0] else {
            Issue.record("expected .paragraph")
            return
        }
    }

    @Test
    func digitDotNotFollowedBySpaceIsNotAnOrderedListMarker() {
        let nodes = self.parse("1.notalist")
        guard case .paragraph = nodes[0] else {
            Issue.record("expected .paragraph")
            return
        }
    }

    @Test
    func digitDotAtEndOfLineIsNotAnOrderedListMarker() {
        let nodes = self.parse("1.")
        guard case .paragraph = nodes[0] else {
            Issue.record("expected .paragraph")
            return
        }
    }

    @Test
    func lineOfOnlyDigitsWithNoMarkerCharIsParagraph() {
        let nodes = self.parse("12345")
        guard case .paragraph = nodes[0] else {
            Issue.record("expected .paragraph")
            return
        }
    }

    @Test
    func isOutOfScopeBlockStarterIsFalseForAnAllSpaceLine() {
        // Unreachable through parse() — a whitespace-only line is always
        // classified `.blank` before this function is ever consulted — but
        // the function's own contract (no non-space content => false) is
        // worth pinning directly.
        let line = SourceLine.split("   ")[0]
        #expect(OrgBlockParser.isOutOfScopeBlockStarter(line) == false)
    }

    @Test
    func tableRowsAreUnknown() {
        let nodes = self.parse("| a | b |")
        guard case .unknown = nodes[0] else {
            Issue.record("expected .unknown")
            return
        }
    }

    @Test
    func propertyDrawerLinesAreUnknown() {
        for source in [":PROPERTIES:", ":END:", ":CUSTOM_ID: foo"] {
            let nodes = self.parse(source)
            guard case .unknown = nodes[0] else {
                Issue.record("expected .unknown for \(source)")
                continue
            }
        }
    }

    @Test
    func malformedColonLineIsParagraph() {
        let nodes = self.parse(":not a drawer")
        guard case .paragraph = nodes[0] else {
            Issue.record("expected .paragraph")
            return
        }
    }

    @Test
    func keyColonLinesAreKeywords() {
        let nodes = self.parse("#+TITLE: My Document")
        guard case .keyword = nodes[0] else {
            Issue.record("expected .keyword")
            return
        }
    }

    @Test
    func hashPlusLinesWithoutAKeyColonAreUnknown() {
        let nodes = self.parse("#+BEGIN_QUOTE")
        guard case .unknown = nodes[0] else {
            Issue.record("expected .unknown")
            return
        }
    }

    @Test
    func commentLinesAreUnknown() {
        for source in ["# a comment", "#"] {
            let nodes = self.parse(source)
            guard case .unknown = nodes[0] else {
                Issue.record("expected .unknown for \(source)")
                continue
            }
        }
    }

    @Test
    func hashWithoutSpaceIsParagraph() {
        let nodes = self.parse("#hashtag")
        guard case .paragraph = nodes[0] else {
            Issue.record("expected .paragraph")
            return
        }
    }

    @Test
    func indentedStarListMarkerBecomesATopLevelListNode() {
        // org has no indentation cap on a fresh top-level list, unlike
        // Markdown — this is a real, un-nested list, not a sublist of
        // anything (there is no enclosing item for it to nest under).
        let nodes = self.parse("  * nested item")
        guard case .list(let list) = nodes[0] else {
            Issue.record("expected .list")
            return
        }
        #expect(list.kind == .unordered(marker: "*"))
        #expect(list.items.count == 1)
    }

    @Test
    func continuationLineIsMergedIntoTheListItem() throws {
        let nodes = self.parse("- item\n  continued")
        #expect(nodes.count == 1)
        guard case .list(let list) = nodes[0] else {
            Issue.record("expected .list")
            return
        }
        #expect(list.items.count == 1)
        let item = try #require(list.items.first)
        #expect(item.blocks.count == 1)
        guard case .paragraph(let paragraph) = item.blocks[0] else {
            Issue.record("expected .paragraph")
            return
        }
        // Continuation lines are joined raw and unstripped, exactly like
        // top-level consumeParagraph joins wrapped lines — the second
        // line's own leading spaces stay part of the joined text.
        #expect(paragraph.inlines == [.text(OrgText(text: "item\n  continued", span: paragraph.span))])
    }

    // MARK: - Lists: siblings, nesting, blanks, family changes

    @Test
    func siblingItemsAtTheSameIndentAndFamilyJoinOneList() {
        let nodes = self.parse("- one\n- two")
        #expect(nodes.count == 1)
        guard case .list(let list) = nodes[0] else {
            Issue.record("expected .list")
            return
        }
        #expect(list.items.count == 2)
    }

    @Test
    func familyChangeEndsTheListAndStartsANewOne() {
        let nodes = self.parse("- one\n+ two")
        #expect(nodes.count == 2)
        guard case .list(let first) = nodes[0], case .list(let second) = nodes[1] else {
            Issue.record("expected two .list nodes")
            return
        }
        #expect(first.kind == .unordered(marker: "-"))
        #expect(first.items.count == 1)
        #expect(second.kind == .unordered(marker: "+"))
        #expect(second.items.count == 1)
    }

    @Test
    func unorderedToOrderedFamilyChangeAlsoEndsTheList() {
        let nodes = self.parse("- one\n1. two")
        #expect(nodes.count == 2)
        guard case .list(let first) = nodes[0], case .list(let second) = nodes[1] else {
            Issue.record("expected two .list nodes")
            return
        }
        #expect(first.kind == .unordered(marker: "-"))
        #expect(second.kind == .ordered(delimiter: ".", start: 1))
    }

    @Test
    func nestedMarkerAtContentIndentStartsASublist() throws {
        let nodes = self.parse("- one\n  - nested\n- two")
        #expect(nodes.count == 1)
        guard case .list(let list) = nodes[0] else {
            Issue.record("expected .list")
            return
        }
        #expect(list.items.count == 2)
        let firstItem = try #require(list.items.first)
        #expect(firstItem.blocks.count == 2)
        guard case .list(let nested) = firstItem.blocks[1] else {
            Issue.record("expected nested .list")
            return
        }
        #expect(nested.items.count == 1)
    }

    @Test
    func overIndentedNestedMarkerStillNests() throws {
        // ">= contentIndent", not "== contentIndent" — a consistently
        // over-indented nesting style (4 spaces per level here, though this
        // item's own contentIndent is only 2) still recurses correctly.
        let nodes = self.parse("- one\n    - over-indented")
        guard case .list(let list) = nodes[0] else {
            Issue.record("expected .list")
            return
        }
        let item = try #require(list.items.first)
        guard case .list(let nested) = item.blocks.last else {
            Issue.record("expected nested .list")
            return
        }
        #expect(nested.items.count == 1)
    }

    @Test
    func familyChangeInsideANestedItemEndsOnlyTheNestedList() throws {
        let nodes = self.parse("- one\n  - nested\n+ two")
        #expect(nodes.count == 2)
        guard case .list(let outer) = nodes[0] else {
            Issue.record("expected .list")
            return
        }
        #expect(outer.items.count == 1)
        let item = try #require(outer.items.first)
        guard case .list(let nested) = item.blocks.last else {
            Issue.record("expected nested .list")
            return
        }
        #expect(nested.items.count == 1)
        guard case .list(let sibling) = nodes[1] else {
            Issue.record("expected second top-level .list")
            return
        }
        #expect(sibling.kind == .unordered(marker: "+"))
    }

    @Test
    func dedentBelowANestedItemsIndentEndsTheNestedList() throws {
        let nodes = self.parse("- one\n  - nested\ntext")
        #expect(nodes.count == 2)
        guard case .list(let outer) = nodes[0] else {
            Issue.record("expected .list")
            return
        }
        let item = try #require(outer.items.first)
        guard case .list = item.blocks.last else {
            Issue.record("expected nested .list")
            return
        }
        guard case .paragraph = nodes[1] else {
            Issue.record("expected trailing .paragraph")
            return
        }
    }

    @Test
    func plainTextAtExactlyItemIndentEndsTheList() {
        // The catch-all case must be unconditional: plain text at exactly
        // itemIndent (0, no indentation at all) matches neither "dedented
        // below itemIndent" nor "between itemIndent and contentIndent" as
        // separately-enumerated conditions, so this pins the true catch-all.
        let nodes = self.parse("- one\nplain text")
        #expect(nodes.count == 2)
        guard case .list = nodes[0] else {
            Issue.record("expected .list")
            return
        }
        guard case .paragraph = nodes[1] else {
            Issue.record("expected .paragraph")
            return
        }
    }

    @Test
    func partiallyIndentedTextBelowContentIndentEndsTheItem() {
        let nodes = self.parse("- one\n text")
        #expect(nodes.count == 2)
        guard case .list = nodes[0] else {
            Issue.record("expected .list")
            return
        }
        guard case .paragraph = nodes[1] else {
            Issue.record("expected .paragraph")
            return
        }
    }

    @Test
    func blankLineFollowedBySameFamilySiblingIsAbsorbedAsLooseSeparator() throws {
        let nodes = self.parse("- one\n\n- two")
        #expect(nodes.count == 1)
        guard case .list(let list) = nodes[0] else {
            Issue.record("expected .list")
            return
        }
        #expect(list.items.count == 2)
        let firstItem = try #require(list.items.first)
        guard case .blank = firstItem.blocks.last else {
            Issue.record("expected trailing .blank absorbed into the first item")
            return
        }
    }

    @Test
    func blankLineFollowedByIndentedContinuationIsAbsorbed() throws {
        let nodes = self.parse("- one\n\n  two")
        #expect(nodes.count == 1)
        guard case .list(let list) = nodes[0] else {
            Issue.record("expected .list")
            return
        }
        let item = try #require(list.items.first)
        #expect(item.blocks.count == 3)
        guard case .paragraph = item.blocks[0] else {
            Issue.record("expected leading .paragraph")
            return
        }
        guard case .blank = item.blocks[1] else {
            Issue.record("expected .blank")
            return
        }
        guard case .paragraph = item.blocks[2] else {
            Issue.record("expected trailing .paragraph")
            return
        }
    }

    @Test
    func twoConsecutiveBlankLinesStayOneListNotTwo() throws {
        // The whole blank run is decided on and consumed atomically — two
        // blank lines between siblings must not fragment one list into two.
        let nodes = self.parse("- one\n\n\n- two")
        #expect(nodes.count == 1)
        guard case .list(let list) = nodes[0] else {
            Issue.record("expected a single .list")
            return
        }
        #expect(list.items.count == 2)
        let firstItem = try #require(list.items.first)
        guard case .blank(let blank) = firstItem.blocks.last else {
            Issue.record("expected one .blank covering both lines")
            return
        }
        #expect(blank.lineCount == 2)
    }

    @Test
    func blankLineNotAbsorbedEndsTheListAndStaysForTheTopLevelConsumer() {
        let nodes = self.parse("- one\n\nparagraph")
        #expect(nodes.count == 3)
        guard case .list(let list) = nodes[0] else {
            Issue.record("expected .list")
            return
        }
        #expect(list.items.count == 1)
        guard case .blank = nodes[1] else {
            Issue.record("expected top-level .blank")
            return
        }
        guard case .paragraph = nodes[2] else {
            Issue.record("expected .paragraph")
            return
        }
    }

    @Test
    func blankRunAtEndOfDocumentIsNotConsumed() {
        let nodes = self.parse("- one\n\n")
        #expect(nodes.count == 2)
        guard case .list(let list) = nodes[0] else {
            Issue.record("expected .list")
            return
        }
        #expect(list.items.count == 1)
        guard case .blank = nodes[1] else {
            Issue.record("expected top-level .blank")
            return
        }
    }

    @Test
    func markerWithMultipleTrailingSpacesComputesContentIndentFromTheActualRun() throws {
        let nodes = self.parse("-   item")
        guard case .list(let list) = nodes[0] else {
            Issue.record("expected .list")
            return
        }
        let item = try #require(list.items.first)
        #expect(item.contentIndent == 4)
        guard case .paragraph(let paragraph) = item.blocks.first else {
            Issue.record("expected .paragraph")
            return
        }
        guard case .text(let text) = paragraph.inlines.first else {
            Issue.record("expected .text")
            return
        }
        #expect(text.text == "item")
    }

    @Test
    func orderedMarkerWithOverflowingDigitsIsNotAListMarker() {
        let nodes = self.parse("99999999999999999999999999999999. item")
        guard case .paragraph = nodes[0] else {
            Issue.record("expected .paragraph")
            return
        }
    }

    @Test
    func topLevelIndentationIsUncappedForOrg() {
        // org has no indentation cap on a fresh top-level list at all,
        // unlike Markdown's `<= 3` — an arbitrarily indented marker still
        // starts a real top-level list.
        let nodes = self.parse("      - deeply indented")
        guard case .list(let list) = nodes[0] else {
            Issue.record("expected .list")
            return
        }
        #expect(list.items.count == 1)
    }

    // MARK: - OrgParser (public entry point)

    @Test
    func orgParserProducesNodesAndPreservesSource() throws {
        let source = "* Title\n\nBody text."
        let tree = try OrgParser().parse(source)
        #expect(tree.source == source)
        #expect(tree.nodes.count == 3)
    }

    @Test
    func orgParserDefaultConfigurationRecognizesStandardKeywords() throws {
        let tree = try OrgParser().parse("* DONE Ship it")
        guard case .heading(let heading) = tree.nodes[0] else {
            Issue.record("expected .heading")
            return
        }
        #expect(heading.todoKeyword == "DONE")
    }
}
