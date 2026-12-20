import IntertextCore
import IntertextMarkdown
import IntertextOrg
import Testing

@testable import IntertextNormalize

/// Link addresses, destination spans, custom IDs, and `#+NAME:` labels from real input.
struct LinkAddressNormalizationTests {

    private func firstLink(_ document: Document) -> Link? {
        for block in document.blocks {
            if case .paragraph(let paragraph) = block {
                for inline in paragraph.inlines {
                    if case .link(let link) = inline {
                        return link
                    }
                }
            }
        }
        return nil
    }

    private func orgLink(_ source: String) throws -> Link? {
        return self.firstLink(Normalizer().normalize(org: try OrgParser().parse(source)).document)
    }

    private func markdownLink(_ source: String) throws -> Link? {
        return self.firstLink(Normalizer().normalize(markdown: try MarkdownParser().parse(source)).document)
    }

    @Test(arguments: [
        ("[[id:3f2a]]", LinkAddress.id("3f2a")),
        ("[[file:design.org]]", LinkAddress.path("design.org", anchor: nil)),
        ("[[file:design.org::*Typography]]", LinkAddress.path("design.org", anchor: .headingTitle("Typography"))),
        ("[[file:design.org::#typo]]", LinkAddress.path("design.org", anchor: .customID("typo"))),
        ("[[file:design.org::rules]]", LinkAddress.path("design.org", anchor: .name("rules"))),
        ("[[file:design.org::]]", LinkAddress.path("design.org", anchor: nil)),
        ("[[./notes/a.org]]", LinkAddress.path("./notes/a.org", anchor: nil)),
        ("[[../a.org::*H]]", LinkAddress.path("../a.org", anchor: .headingTitle("H"))),
        ("[[/a.org]]", LinkAddress.path("/a.org", anchor: nil)),
        ("[[https://example.com][x]]", LinkAddress.url("https://example.com")),
        ("[[mailto:a@example.com]]", LinkAddress.url("mailto:a@example.com")),
        ("[[design.org]]", LinkAddress.anchor(.name("design.org"))),
        ("[[*Typography]]", LinkAddress.anchor(.headingTitle("Typography"))),
        ("[[#typo]]", LinkAddress.anchor(.customID("typo"))),
        ("[[1st: thing]]", LinkAddress.anchor(.name("1st: thing"))),
        ("[[svn+ssh://host/repo]]", LinkAddress.url("svn+ssh://host/repo")),
        ("[[x-a1.b:value]]", LinkAddress.url("x-a1.b:value")),
        ("[[weird scheme:x]]", LinkAddress.anchor(.name("weird scheme:x"))),
        ("[[ünicode:x]]", LinkAddress.anchor(.name("ünicode:x")))
    ])
    func orgAddresses(source: String, expected: LinkAddress) throws {
        #expect(try self.orgLink(source)?.address == expected)
    }

    @Test(arguments: [
        ("[x](id:3f2a)", LinkAddress.id("3f2a")),
        ("[x](#typography)", LinkAddress.anchor(.slug("typography"))),
        ("[x](#caf%C3%A9)", LinkAddress.anchor(.slug("café"))),
        ("[x](design.md)", LinkAddress.path("design.md", anchor: nil)),
        ("[x](my%20notes.md#part%20two)", LinkAddress.path("my notes.md", anchor: .slug("part two"))),
        ("[x](design.md#)", LinkAddress.path("design.md", anchor: nil)),
        ("[x](file:a/b.md)", LinkAddress.path("a/b.md", anchor: nil)),
        ("[x](file:///a/b.md)", LinkAddress.url("file:///a/b.md")),
        ("[x](https://example.com)", LinkAddress.url("https://example.com")),
        ("[x](bad%zz.md)", LinkAddress.path("bad%zz.md", anchor: nil))
    ])
    func markdownAddresses(source: String, expected: LinkAddress) throws {
        #expect(try self.markdownLink(source)?.address == expected)
    }

    @Test
    func destinationSpansCoverOnlyTheDestination() throws {
        let orgSource = "[[file:a.org][A]]"
        let org = try #require(try self.orgLink(orgSource)?.destinationSpan)
        #expect(orgSource.substring(in: org) == "file:a.org")

        let markdownSource = "[A](a.md \"title\")"
        let markdown = try #require(try self.markdownLink(markdownSource)?.destinationSpan)
        #expect(markdownSource.substring(in: markdown) == "a.md")
    }

    @Test
    func orgCustomIDComesFromTheHeadingDrawer() throws {
        let document = Normalizer().normalize(org: try OrgParser().parse("* H\n:PROPERTIES:\n:CUSTOM_ID: typo\n:END:\n* Plain\n")).document
        let customIDs: [String?] = document.blocks.compactMap { block in
            if case .heading(let heading) = block {
                return heading.customID
            }
            return nil
        }
        #expect(customIDs == ["typo", nil])
    }

    @Test
    func orgNameAttachesToTheBlockBelow() throws {
        let source = "#+NAME: para\nText.\n\n#+NAME: items\n- a\n\n#+NAME: code\n#+BEGIN_SRC swift\nx\n#+END_SRC\n\n#+NAME: loose\n\nUnnamed.\n"
        let blocks = Normalizer().normalize(org: try OrgParser().parse(source)).document.blocks
        var names: [String?] = []
        for block in blocks {
            switch block {
                case .paragraph(let paragraph):
                    names.append(paragraph.name)
                case .list(let list):
                    names.append(list.name)
                case .codeBlock(let codeBlock):
                    names.append(codeBlock.name)
                default:
                    names.append("unexpected")
            }
        }
        #expect(names == ["para", "items", "code", nil])
    }
}
