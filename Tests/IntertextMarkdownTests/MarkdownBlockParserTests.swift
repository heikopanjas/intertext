import IntertextCore
import Testing

@testable import IntertextMarkdown

struct MarkdownBlockParserTests {

    private func parse(_ source: String) -> [MarkdownNode] {
        return MarkdownBlockParser().parse(source)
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

    // MARK: - ATX headings

    @Test
    func simpleHeadingHasLevelAndTitle() {
        let nodes = self.parse("# Title")
        guard case .heading(let heading) = nodes[0] else {
            Issue.record("expected .heading")
            return
        }
        #expect(heading.level == 1)
        #expect(heading.title == [.text(MarkdownText(text: "Title", span: heading.titleSpan))])
        #expect(heading.closingSequenceSpan == nil)
    }

    @Test
    func headingLevelCountsHashes() {
        let nodes = self.parse("### Deep")
        guard case .heading(let heading) = nodes[0] else {
            Issue.record("expected .heading")
            return
        }
        #expect(heading.level == 3)
    }

    @Test
    func hashtagWithoutSpaceIsNotAHeading() {
        // R5: `#hashtag` is not a heading (space required).
        let nodes = self.parse("#hashtag")
        guard case .paragraph = nodes[0] else {
            Issue.record("expected .paragraph")
            return
        }
    }

    @Test
    func bareHashIsAnEmptyHeading() {
        // R5: `#` alone is an empty heading.
        let nodes = self.parse("#")
        guard case .heading(let heading) = nodes[0] else {
            Issue.record("expected .heading")
            return
        }
        #expect(heading.level == 1)
        #expect(heading.title.isEmpty == true)
    }

    @Test
    func sevenHashesIsAParagraph() {
        // R5: ATX only supports 1-6.
        let nodes = self.parse("####### too many")
        guard case .paragraph = nodes[0] else {
            Issue.record("expected .paragraph")
            return
        }
    }

    @Test
    func threeLeadingSpacesAreAllowed() {
        let nodes = self.parse("   # Title")
        guard case .heading(let heading) = nodes[0] else {
            Issue.record("expected .heading")
            return
        }
        #expect(heading.indentation == 3)
        #expect(heading.level == 1)
    }

    @Test
    func fourLeadingSpacesIsIndentedCodeNotAHeading() {
        // R5 / indentation rule: 4+ leading spaces is out of scope.
        let nodes = self.parse("    # not a heading")
        guard case .unknown = nodes[0] else {
            Issue.record("expected .unknown")
            return
        }
    }

    @Test
    func closingHashSequenceIsSeparatedFromTitle() {
        let nodes = self.parse("# Title ##")
        guard case .heading(let heading) = nodes[0] else {
            Issue.record("expected .heading")
            return
        }
        #expect(heading.closingSequenceSpan != nil)
        #expect(heading.title == [.text(MarkdownText(text: "Title", span: heading.titleSpan))])
    }

    @Test
    func closingHashSequenceMustBePrecededBySpace() {
        // A run of `#` glued onto the title (no separating space) is just more title text.
        let nodes = self.parse("# Title##")
        guard case .heading(let heading) = nodes[0] else {
            Issue.record("expected .heading")
            return
        }
        #expect(heading.closingSequenceSpan == nil)
        #expect(heading.title == [.text(MarkdownText(text: "Title##", span: heading.titleSpan))])
    }

    @Test
    func closingSequenceOnlyHeadingHasEmptyTitle() {
        let nodes = self.parse("# ##")
        guard case .heading(let heading) = nodes[0] else {
            Issue.record("expected .heading")
            return
        }
        #expect(heading.closingSequenceSpan != nil)
        #expect(heading.title.isEmpty == true)
    }

    @Test
    func trailingSpacesAfterTitleAreIncludedButDoNotPreventEndOfLine() {
        let nodes = self.parse("# Title  ")
        guard case .heading(let heading) = nodes[0] else {
            Issue.record("expected .heading")
            return
        }
        #expect(heading.closingSequenceSpan == nil)
        #expect(heading.title == [.text(MarkdownText(text: "Title  ", span: heading.titleSpan))])
    }

    @Test
    func nonHashWordAfterTitleIsNotAClosingSequence() {
        let nodes = self.parse("# Title extra")
        guard case .heading(let heading) = nodes[0] else {
            Issue.record("expected .heading")
            return
        }
        #expect(heading.closingSequenceSpan == nil)
        #expect(heading.title == [.text(MarkdownText(text: "Title extra", span: heading.titleSpan))])
    }

    // MARK: - Paragraphs

    @Test
    func singleLineParagraph() {
        let nodes = self.parse("hello world")
        guard case .paragraph(let paragraph) = nodes[0] else {
            Issue.record("expected .paragraph")
            return
        }
        #expect(paragraph.inlines == [.text(MarkdownText(text: "hello world", span: paragraph.span))])
    }

    @Test
    func multiLineParagraphPreservesInteriorNewline() {
        let nodes = self.parse("line one\nline two")
        #expect(nodes.count == 1)
        guard case .paragraph(let paragraph) = nodes[0] else {
            Issue.record("expected .paragraph")
            return
        }
        #expect(paragraph.inlines == [.text(MarkdownText(text: "line one\nline two", span: paragraph.span))])
    }

    @Test
    func paragraphStopsBeforeHeading() {
        let nodes = self.parse("text\n# Heading")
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

    // MARK: - Fenced code blocks

    @Test
    func backtickFenceCapturesLanguageAndBody() {
        let nodes = self.parse("```swift\nlet x = 1\n```")
        guard case .fencedCodeBlock(let block) = nodes[0] else {
            Issue.record("expected .fencedCodeBlock")
            return
        }
        #expect(block.language == "swift")
        #expect(block.body == "let x = 1\n")
        #expect(block.fenceCharacter == "`")
        #expect(block.closingFenceSpan != nil)
    }

    @Test
    func tildeFenceIsSupported() {
        let nodes = self.parse("~~~js\nconsole.log(1)\n~~~")
        guard case .fencedCodeBlock(let block) = nodes[0] else {
            Issue.record("expected .fencedCodeBlock")
            return
        }
        #expect(block.fenceCharacter == "~")
        #expect(block.language == "js")
    }

    @Test
    func backtickInfoStringContainingBacktickIsNotAFence() {
        let nodes = self.parse("```a`b\nnot code\n```")
        guard case .paragraph = nodes[0] else {
            Issue.record("expected .paragraph")
            return
        }
    }

    @Test
    func tildeInfoStringMayContainBacktick() {
        let nodes = self.parse("~~~a`b\ncode\n~~~")
        guard case .fencedCodeBlock(let block) = nodes[0] else {
            Issue.record("expected .fencedCodeBlock")
            return
        }
        #expect(block.infoString == "a`b")
    }

    @Test
    func closingFenceMustBeAtLeastAsLongAsOpening() {
        let nodes = self.parse("````\nbody\n```\nmore\n````")
        guard case .fencedCodeBlock(let block) = nodes[0] else {
            Issue.record("expected .fencedCodeBlock")
            return
        }
        #expect(block.body == "body\n```\nmore\n")
        #expect(block.closingFenceSpan != nil)
    }

    @Test
    func closingFenceWithTrailingSpaceStillTerminates() {
        let nodes = self.parse("```\nbody\n```  ")
        guard case .fencedCodeBlock(let block) = nodes[0] else {
            Issue.record("expected .fencedCodeBlock")
            return
        }
        #expect(block.closingFenceSpan != nil)
    }

    @Test
    func closingFenceWithTrailingContentDoesNotTerminate() {
        let nodes = self.parse("```\n```x\n```")
        guard case .fencedCodeBlock(let block) = nodes[0] else {
            Issue.record("expected .fencedCodeBlock")
            return
        }
        #expect(block.body == "```x\n")
    }

    @Test
    func closingFenceIndentedFourOrMoreSpacesDoesNotTerminate() {
        let nodes = self.parse("```\nbody\n    ```")
        guard case .fencedCodeBlock(let block) = nodes[0] else {
            Issue.record("expected .fencedCodeBlock")
            return
        }
        #expect(block.closingFenceSpan == nil)
        #expect(block.body == "body\n    ```")
    }

    @Test
    func unterminatedFenceHasNilClosingSpanAndConsumesRestOfFile() {
        let nodes = self.parse("```swift\nlet x = 1\nlet y = 2")
        #expect(nodes.count == 1)
        guard case .fencedCodeBlock(let block) = nodes[0] else {
            Issue.record("expected .fencedCodeBlock")
            return
        }
        #expect(block.closingFenceSpan == nil)
        #expect(block.body == "let x = 1\nlet y = 2")
    }

    @Test
    func fenceWithNoBodyAndNoClosingFallsBackToOpeningSpan() {
        let nodes = self.parse("```swift")
        guard case .fencedCodeBlock(let block) = nodes[0] else {
            Issue.record("expected .fencedCodeBlock")
            return
        }
        #expect(block.closingFenceSpan == nil)
        #expect(block.body == "")
        #expect(block.span.end == block.openingFenceSpan.end)
    }

    @Test
    func fenceStrippedBodyRemovesOpeningIndentation() {
        let nodes = self.parse("  ```swift\n  let x = 1\n  let y = 2\n  ```")
        guard case .fencedCodeBlock(let block) = nodes[0] else {
            Issue.record("expected .fencedCodeBlock")
            return
        }
        #expect(block.indentation == 2)
        #expect(block.strippedBody == "let x = 1\nlet y = 2\n")
    }

    @Test
    func fenceZeroIndentationReturnsBodyUnchanged() {
        let nodes = self.parse("```swift\nlet x = 1\n```")
        guard case .fencedCodeBlock(let block) = nodes[0] else {
            Issue.record("expected .fencedCodeBlock")
            return
        }
        #expect(block.strippedBody == block.body)
    }

    @Test
    func fenceWithNoInfoStringHasNilLanguageAndSpan() {
        let nodes = self.parse("```\nbody\n```")
        guard case .fencedCodeBlock(let block) = nodes[0] else {
            Issue.record("expected .fencedCodeBlock")
            return
        }
        #expect(block.infoString == "")
        #expect(block.infoStringSpan == nil)
        #expect(block.language == nil)
    }

    @Test
    func shortFenceIsNotRecognized() {
        let nodes = self.parse("``\nnot code\n``")
        guard case .paragraph = nodes[0] else {
            Issue.record("expected .paragraph")
            return
        }
    }

    // MARK: - Unknown (out-of-scope) lines

    @Test
    func unorderedListMarkersBecomeListNodes() {
        for (source, marker) in [("- item", Character("-")), ("+ item", Character("+")), ("* item", Character("*"))] {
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
    func blockQuotesAreUnknown() {
        let nodes = self.parse("> quoted")
        guard case .unknown = nodes[0] else {
            Issue.record("expected .unknown")
            return
        }
    }

    @Test
    func htmlBlocksAreUnknown() {
        let nodes = self.parse("<div>")
        guard case .unknown = nodes[0] else {
            Issue.record("expected .unknown")
            return
        }
    }

    @Test
    func thematicBreaksAreUnknown() {
        for source in ["---", "***", "___", "===="] {
            let nodes = self.parse(source)
            guard case .unknown = nodes[0] else {
                Issue.record("expected .unknown for \(source)")
                continue
            }
        }
    }

    @Test
    func hyphenNotFollowedBySpaceOrRepeatedIsNotAListMarker() {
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
    func lineOfOnlyDigitsIsParagraph() {
        let nodes = self.parse("12345")
        guard case .paragraph = nodes[0] else {
            Issue.record("expected .paragraph")
            return
        }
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
        #expect(paragraph.inlines == [.text(MarkdownText(text: "item\n  continued", span: paragraph.span))])
    }

    // MARK: - Lists: siblings, nesting, blanks, family changes, indentation cap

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
        #expect(second.kind == .unordered(marker: "+"))
    }

    @Test
    func sameDelimiterOrderedItemsContinueOneListRegardlessOfNumber() {
        let nodes = self.parse("1. one\n2. two")
        #expect(nodes.count == 1)
        guard case .list(let list) = nodes[0] else {
            Issue.record("expected .list")
            return
        }
        #expect(list.kind == .ordered(delimiter: ".", start: 1))
        #expect(list.items.count == 2)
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
        guard case .list(let list) = nodes[0] else {
            Issue.record("expected .list")
            return
        }
        let item = try #require(list.items.first)
        #expect(item.blocks.count == 3)
        guard case .blank = item.blocks[1] else {
            Issue.record("expected .blank")
            return
        }
    }

    @Test
    func twoConsecutiveBlankLinesStayOneListNotTwo() throws {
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
    func threeLeadingSpacesIsAFreshTopLevelList() {
        // Mirrors fencedCodeBlockOpening's own `<= 3` cap.
        let nodes = self.parse("   - item")
        guard case .list = nodes[0] else {
            Issue.record("expected .list")
            return
        }
    }

    @Test
    func fourLeadingSpacesIsIndentedCodeNotAFreshTopLevelList() {
        let nodes = self.parse("    - item")
        guard case .unknown = nodes[0] else {
            Issue.record("expected .unknown (indented code block)")
            return
        }
    }

    @Test
    func nestedMarkerPastFourColumnsStillRecognizesEvenThoughATopLevelListWouldNot() throws {
        // The nested-marker check inside parseListItem must use the
        // uncapped rawListMarker, not topLevelListMarker — otherwise deep
        // nesting silently breaks once a level's contentIndent exceeds 3.
        let nodes = self.parse("- one\n  - two\n    - three")
        guard case .list(let outer) = nodes[0] else {
            Issue.record("expected .list")
            return
        }
        let outerItem = try #require(outer.items.first)
        guard case .list(let middle) = outerItem.blocks.last else {
            Issue.record("expected middle nested .list")
            return
        }
        let middleItem = try #require(middle.items.first)
        guard case .list(let innermost) = middleItem.blocks.last else {
            Issue.record("expected innermost nested .list")
            return
        }
        #expect(innermost.items.count == 1)
    }

    @Test
    func isOutOfScopeBlockStarterIsFalseForAnAllSpaceLine() {
        let line = SourceLine.split("   ")[0]
        #expect(MarkdownBlockParser.isOutOfScopeBlockStarter(line) == false)
    }

    // MARK: - MarkdownParser (public entry point)

    @Test
    func markdownParserProducesNodesAndPreservesSource() throws {
        let source = "# Title\n\nBody text."
        let tree = try MarkdownParser().parse(source)
        #expect(tree.source == source)
        #expect(tree.nodes.count == 3)
    }
}
