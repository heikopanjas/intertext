import IntertextCore
import Testing

@testable import IntertextStyle

/// `.transclusion` rules: the frame's display mode by target kind.
struct TransclusionStyleTests {

    private func block(_ address: LinkAddress?, displayMode: TransclusionDisplayMode? = nil) -> Block {
        let link = Link(rawDestination: "x", label: [.text("label")], address: address)
        return .transclusion(TransclusionBlock(link: link, displayMode: displayMode))
    }

    @Test(arguments: [
        (LinkAddress.path("a.md", anchor: nil), TransclusionTargetKind.document),
        (.path("a.md", anchor: .slug("h")), .section),
        (.path("a.org", anchor: .name("n")), .fragment),
        (.anchor(.headingTitle("H")), .section),
        (.anchor(.name("n")), .fragment),
        (.id("x"), .document),
        (.url("https://example.com"), .document)
    ])
    func spelledKinds(address: LinkAddress, expected: TransclusionTargetKind) {
        guard case .transclusion(let transclusion) = self.block(address) else {
            Issue.record("expected a transclusion")
            return
        }
        #expect(TransclusionTargetKind.spelled(by: transclusion) == expected)
    }

    @Test
    func handBuiltTransclusionsWithoutAnAddressCountAsDocuments() {
        guard case .transclusion(let transclusion) = self.block(nil) else {
            Issue.record("expected a transclusion")
            return
        }
        #expect(TransclusionTargetKind.spelled(by: transclusion) == .document)
    }

    @Test
    func rulesPickTheDisplayModeAndTheSourceOverridesIt() {
        let theme = Theme(rules: [
            StyleRule(selector: .transclusion(.section), textStyle: TextStyleOverrides(fontWeight: .light), blockStyle: BlockStyleOverrides(indent: 8, transclusionDisplay: .blockQuote)),
            StyleRule(selector: .transclusion(.document), blockStyle: BlockStyleOverrides(transclusionDisplay: .excerpt(maxLength: 100)))
        ])
        let document = Document(blocks: [
            self.block(.anchor(.slug("h"))),
            self.block(.anchor(.slug("h")), displayMode: .inline),
            self.block(.path("a.md", anchor: nil)),
            self.block(.anchor(.name("n")))
        ])
        let styled = theme.resolve(document).blocks
        #expect(styled.map(\.blockStyle.transclusionDisplay) == [.blockQuote, .inline, .excerpt(maxLength: 100), .full])
        #expect(styled[0].blockStyle.indent == 8)
        #expect(styled[0].inlines == [StyledInline(textStyle: TextStyle(fontFamily: "System", fontSize: 16, fontWeight: .light))])
    }

    @Test
    func callersCanPassTheResolvedKind() {
        let theme = Theme(rules: [StyleRule(selector: .transclusion(.fragment), blockStyle: BlockStyleOverrides(transclusionDisplay: .inline))])
        let styled = theme.resolve(Document(blocks: [self.block(.id("x"))]), targetKind: { _ in return .fragment })
        #expect(styled.blocks[0].blockStyle.transclusionDisplay == .inline)
    }

    @Test
    func displayOverridesMergeAndApply() {
        let merged = BlockStyleOverrides(transclusionDisplay: .full).merging(BlockStyleOverrides(transclusionDisplay: .inline))
        #expect(merged.transclusionDisplay == .inline)
        #expect(BlockStyleOverrides(transclusionDisplay: .full).merging(BlockStyleOverrides()).transclusionDisplay == .full)
        #expect(BlockStyleOverrides().applied(to: BlockStyle(transclusionDisplay: .blockQuote)).transclusionDisplay == .blockQuote)
    }
}
