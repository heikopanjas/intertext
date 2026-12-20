import IntertextCore
import Testing

@testable import IntertextPresentation

/// Mapping between presentation positions and source offsets.
struct PresentationMappingTests {

    private static let markdown = [
        "# A *b* `c`\n\nSome **strong _nested_** and [a *link*](x.md).\n",
        "- one\r\n- two\r\n  - deep `x`\r\n",
        "```swift\r\nlet a = 1\r\n  b\r\n```\n",
        "para\r\nover\r\nlines <!-- id: p -->\n",
        "[T](t.md) <!-- transclude -->\n\n<div>\nraw\n</div>\n"
    ]

    private static let org = [
        "* TODO Title /em/ :tag:\nBody *bold _u_* ~code~ [[x][lab /el/]]\n",
        "  #+BEGIN_SRC c\n  int a;\n    b;\n  #+END_SRC\n",
        "- a\n  - b\n- c\n"
    ]

    /// Every offset that maps to the source maps back to itself, with either affinity, and
    /// text copied verbatim matches the source bytes.
    private func verifyRoundTrips(_ snapshot: PresentationSnapshot, source: String) {
        let bytes = Array(source.utf8)
        for (index, block) in snapshot.blocks.enumerated() {
            let text = Array(block.text.utf8)
            for origin in block.origins where origin.mapsEveryOffset == true {
                #expect(Array(text[origin.text]) == bytes[origin.source].map { $0 == 0x0D ? 0x0A : $0 })
            }
            for offset in 0 ... text.count {
                for affinity in [MappingAffinity.preceding, .following] {
                    let position = PresentationPosition(block: index, offset: offset)
                    guard let source = snapshot.sourceOffset(at: position, affinity: affinity) else {
                        continue
                    }
                    #expect(snapshot.position(forSource: source, affinity: affinity) == position, "block \(index) offset \(offset) \(affinity)")
                }
            }
        }
    }

    @Test(arguments: Self.markdown)
    func markdownPositionsRoundTrip(source: String) {
        self.verifyRoundTrips(PresentationFixture.snapshot(source), source: source)
    }

    @Test(arguments: Self.org)
    func orgPositionsRoundTrip(source: String) {
        self.verifyRoundTrips(PresentationFixture.snapshot(source, format: .org), source: source)
    }

    @Test
    func affinityPicksASideOfHiddenMarkup() {
        let snapshot = PresentationFixture.snapshot("**hello** world")
        #expect(snapshot.blocks[0].text == "hello world")
        #expect(snapshot.sourceOffset(at: PresentationPosition(block: 0, offset: 0)) == 2)
        #expect(snapshot.sourceOffset(at: PresentationPosition(block: 0, offset: 5), affinity: .preceding) == 7)
        #expect(snapshot.sourceOffset(at: PresentationPosition(block: 0, offset: 5), affinity: .following) == 9)
        #expect(snapshot.position(forSource: 0, affinity: .preceding) == PresentationPosition(block: 0, offset: 0))
        #expect(snapshot.position(forSource: 1, affinity: .following) == PresentationPosition(block: 0, offset: 0))
        #expect(snapshot.position(forSource: 8, affinity: .preceding) == PresentationPosition(block: 0, offset: 5))
        #expect(snapshot.position(forSource: 8, affinity: .following) == PresentationPosition(block: 0, offset: 5))
        let alone = PresentationFixture.snapshot("**hello**")
        #expect(alone.position(forSource: 9, affinity: .following) == PresentationPosition(block: 0, offset: 5))
        #expect(alone.position(forSource: 0, affinity: .following) == PresentationPosition(block: 0, offset: 0))
    }

    @Test
    func normalizedLineEndingsDontShiftPositions() {
        let snapshot = PresentationFixture.snapshot("ab\r\ncd\r\nef")
        #expect(snapshot.blocks[0].text == "ab\ncd\nef")
        #expect(snapshot.sourceOffset(at: PresentationPosition(block: 0, offset: 7)) == 9)
        #expect(snapshot.sourceOffset(at: PresentationPosition(block: 0, offset: 3), affinity: .following) == 4)
        #expect(snapshot.position(forSource: 9) == PresentationPosition(block: 0, offset: 7))
        #expect(snapshot.position(forSource: 3, affinity: .preceding) == PresentationPosition(block: 0, offset: 2))
        #expect(snapshot.position(forSource: 3, affinity: .following) == PresentationPosition(block: 0, offset: 3))
        // Inside a normalized terminator longer than one byte, only its ends map.
        #expect(snapshot.sourceOffset(at: PresentationPosition(block: 0, offset: 2), affinity: .following) == 2)
    }

    @Test
    func droppedIndentationLiesBetweenPositions() {
        let snapshot = PresentationFixture.snapshot("- one\n\n  more\n  two")
        #expect(snapshot.blocks.map(\.text) == ["one", "more\ntwo"])
        #expect(snapshot.sourceOffset(at: PresentationPosition(block: 1, offset: 0), affinity: .following) == 9)
        #expect(snapshot.sourceOffset(at: PresentationPosition(block: 1, offset: 5), affinity: .preceding) == 14)
        #expect(snapshot.sourceOffset(at: PresentationPosition(block: 1, offset: 5), affinity: .following) == 16)
        #expect(snapshot.position(forSource: 15, affinity: .following) == PresentationPosition(block: 1, offset: 5))
    }

    @Test
    func unmappedPlacesHaveNoPosition() {
        let snapshot = PresentationFixture.snapshot("# A\n\nb\n")
        #expect(snapshot.position(forSource: 4) == nil)
        #expect(snapshot.sourceOffset(at: PresentationPosition(block: 2, offset: 0)) == nil)
        #expect(snapshot.sourceOffset(at: PresentationPosition(block: -1, offset: 0)) == nil)
        #expect(snapshot.sourceOffset(at: PresentationPosition(block: 1, offset: 9)) == nil)
    }

    @Test
    func longTerminatorsMapOnlyTheirEnds() {
        let origin = TextOrigin(text: 0 ..< 2, source: 0 ..< 5)
        let block = PresentationBlock(kind: .paragraph, textStyle: .builtInDefault, runs: [PresentationRun(text: "ab", textStyle: .builtInDefault, origins: [origin])], source: 0 ..< 5)
        #expect(block.origins == [origin])
        let content = Document(blocks: [.paragraph(Paragraph(inlines: [.text("ab")], span: SourceSpan(start: .start, end: SourceLocation(utf8Offset: 5, line: 2, column: 4))))])
        let origins = [BlockOrigin(span: content.blocks.first?.span, inlines: [InlineOrigin(text: [origin])])]
        let custom = PresentationSnapshot(document: PresentationFixture.uri, revision: .initial, content: content, origins: origins)
        #expect(custom.blocks.first?.runs.first?.origins == block.runs.first?.origins)
        #expect(custom.sourceOffset(at: PresentationPosition(block: 0, offset: 1)) == 5)
        #expect(custom.position(forSource: 3, affinity: .preceding) == PresentationPosition(block: 0, offset: 0))
        #expect(custom.position(forSource: 3, affinity: .following) == PresentationPosition(block: 0, offset: 2))
    }
}
