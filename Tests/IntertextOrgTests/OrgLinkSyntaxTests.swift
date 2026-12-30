import IntertextCore
import Testing

@testable import IntertextOrg

/// Brackets in links, as org-element reads them. The expected values come from Emacs with org 9.8.7.
struct OrgLinkSyntaxTests {

    private static func links(_ text: String) -> [OrgLink] {
        return OrgInlineParser.parse(Substring(text), startingAt: .start).compactMap { inline in
            guard case .link(let link) = inline else {
                return nil
            }
            return link
        }
    }

    private static func label(_ link: OrgLink, in text: String) -> String? {
        return link.labelSpan.map { String(decoding: text.utf8.dropFirst($0.start.utf8Offset).prefix($0.end.utf8Offset - $0.start.utf8Offset), as: UTF8.self) }
    }

    @Test(arguments: [
        ("[[id:x][part ] end]]", "part ] end"), ("[[id:x][see [1] now]]", "see [1] now"), ("[[id:x][ends]]]", "ends"), ("[[id:x][a]]b]]", "a"), ("[[id:x][a [[b]]", "a [[b"),
        ("[[id:x][*b* ] /i/]]", "*b* ] /i/")
    ])
    func aLabelEndsAtTheFirstTwoBrackets(text: String, label: String) throws {
        let link = try #require(Self.links(text).first)
        #expect(Self.links(text).count == 1)
        #expect(link.target == "id:x")
        #expect(Self.label(link, in: text) == label)
    }

    @Test
    func aLabelStillHoldsEmphasis() throws {
        let link = try #require(Self.links("[[id:x][*b* ] /i/]]").first)
        #expect(link.label.count == 3)
    }

    @Test(arguments: [("[[file:B\\].org][go]]", "file:B\\].org"), ("[[a\\\\][b]]", "a\\\\"), ("[[a\\b][c]]", "a\\b"), ("[[a\\[1\\]]]", "a\\[1\\]")])
    func backslashesEscapeBracketsInATarget(text: String, target: String) throws {
        #expect(try #require(Self.links(text).first).target == target)
    }

    @Test(arguments: ["[[file:B].org][go]]", "[[a\\]", "[[a\\", "[[t][label]x", "[[a[b]]", "[[]]", "[[][b]]"])
    func otherBracketsMakeNoLink(text: String) {
        #expect(Self.links(text).isEmpty == true)
    }

    @Test(arguments: [("file:B].org", "file:B\\].org"), ("a[1]", "a\\[1\\]"), ("a\\]", "a\\\\\\]"), ("a\\", "a\\\\"), ("a\\b", "a\\b"), ("id:x", "id:x"), ("", "")])
    func escapingComesBack(target: String, written: String) {
        #expect(OrgLinkEscape.escaped(target) == written)
        #expect(OrgLinkEscape.unescaped(written) == target)
    }

    /// Without the end of a label, each of these would be searched for one up to the end of the text.
    @Test(.timeLimit(.minutes(1)))
    func manyUnfinishedLinksStayFast() {
        let text = String(repeating: "[[a][b *c ", count: 20_000)
        #expect(Self.links(text).isEmpty == true)
        #expect(Self.links(text + "[[a][b]]").count == 1)
    }
}
