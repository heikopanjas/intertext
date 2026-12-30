import Foundation
import IntertextCore
import IntertextIndex
import Testing

@testable import IntertextWorkspace

/// Creating links and transclusions by ID, with ID insertion into headings and blocks.
struct WorkspaceLinkingTests {

    private static func key(_ path: String) -> FileKey {
        return FileKey(root: "notes", path: path)
    }

    private static let org = Self.key("doc.org")
    private static let markdown = Self.key("doc.md")
    private static let reader = Self.key("reader.md")
    private static let orgReader = Self.key("reader.org")

    private static let sources: [FileKey: String] = [
        Self.org: """
        :PROPERTIES:
        :ID: org-doc
        :END:
        * Heading A
        * Heading B
        SCHEDULED: <2026-12-03>
        * Heading C
        :PROPERTIES:
        :CUSTOM_ID: c
        :END:
        #+NAME: para
        Paragraph.

        - org item
        - second item

        #+BEGIN_SRC swift
        x
        #+END_SRC
        * Done <!-- not an id -->
        * Last
        """,
        Self.markdown: "---\nid: md-doc\n---\n# Title\n\nPara text.\n\n- item one\n  - nested item\n  - nested two\n\n```\ncode\n```\n",
        Self.reader: "Start.\n",
        Self.orgReader: "Start.\n"
    ]

    private func workspace(_ sources: [FileKey: String] = Self.sources) throws -> Workspace {
        let counter = Counter()
        var workspace = Workspace(makeID: { return "new-\(counter.next())" })
        for (file, source) in sources.sorted(by: { $0.key < $1.key }) {
            try workspace.update(file: file, source: source)
        }
        return workspace
    }

    /// The span of the first block in `file` matching `predicate`, searching list items too.
    private func span(in workspace: Workspace, _ file: FileKey, where predicate: (Block) -> Bool) throws -> SourceSpan {
        let blocks = try #require(workspace.files[file]?.document.blocks)
        return try #require(blocks.first(where: predicate)?.span)
    }

    private func heading(_ title: String) -> (Block) -> Bool {
        return { block in
            if case .heading(let heading) = block {
                return heading.title == [.text(title)]
            }
            return false
        }
    }

    /// Creates a link from `reader.md` to the element at `span`, applies every edit, re-indexes,
    /// and returns what the new link resolves to.
    private func linkAndResolve(_ workspace: Workspace, to destination: LinkDestination) throws -> (creation: LinkCreation, target: LinkTarget) {
        let creation = try #require(workspace.createLink(to: destination, in: Self.reader, at: .start, label: "x", kind: .link))
        let after = try self.workspace(try EditFixture.applying(creation.edits, to: Self.sources))
        return (creation, after.index.resolve(.id(creation.id), from: Self.reader).target)
    }

    @Test(arguments: ["Heading A", "Heading B", "Heading C", "Last"])
    func orgHeadingsGetADrawerID(title: String) throws {
        let workspace = try self.workspace()
        let result = try self.linkAndResolve(workspace, to: .element(Self.org, span: try self.span(in: workspace, Self.org, where: self.heading(title))))
        #expect(result.creation.edits.count == 2)
        #expect(result.creation.text == "[x](id:\(result.creation.id))")
        guard case .section(let document, let heading) = result.target else {
            Issue.record("expected a section, got \(result.target)")
            return
        }
        #expect(document.file == Self.org)
        #expect(heading.rawValue == result.creation.id)
    }

    @Test
    func orgBlocksGetAnAttrIntertextLine() throws {
        let workspace = try self.workspace()
        let kinds: [(Block) -> Bool] = [
            { block in
                if case .paragraph = block {
                    return true
                }
                return false
            },
            { block in
                if case .list = block {
                    return true
                }
                return false
            },
            { block in
                if case .codeBlock = block {
                    return true
                }
                return false
            }
        ]
        for predicate in kinds {
            let result = try self.linkAndResolve(workspace, to: .element(Self.org, span: try self.span(in: workspace, Self.org, where: predicate)))
            #expect(result.creation.edits.first?.edit.replacement == "#+ATTR_INTERTEXT: :id \(result.creation.id)\n")
            #expect(result.target.file == Self.org)
        }
    }

    @Test
    func orgSpansThatNameNoElementGetNoID() throws {
        let span = SourceSpan(start: .start, end: IntertextCore.SourceLocation(utf8Offset: 1, line: 1, column: 2))
        #expect(try self.workspace().createLink(to: .element(Self.org, span: span), in: Self.reader, at: .start, label: "", kind: .link) == nil)
    }

    @Test
    func orgListItemsCantCarryAnID() throws {
        let workspace = try self.workspace()
        let blocks = try #require(workspace.files[Self.org]?.document.blocks)
        guard
            case .list(let list) = try #require(
                blocks.first(where: { block in
                    if case .list = block {
                        return true
                    }
                    return false
                }))
        else {
            Issue.record("expected a list")
            return
        }
        let itemSpan = try #require(list.items.first?.span)
        #expect(workspace.createLink(to: .listItem(Self.org, span: itemSpan), in: Self.reader, at: .start, label: "", kind: .link) == nil)
    }

    @Test
    func markdownElementsGetComments() throws {
        let workspace = try self.workspace()
        let blocks = try #require(workspace.files[Self.markdown]?.document.blocks)
        var destinations: [LinkDestination] = blocks.compactMap(\.span).map { .element(Self.markdown, span: $0) }
        guard case .list(let list) = blocks[2], case .list(let nested) = list.items[0].blocks[1] else {
            Issue.record("expected a list with a nested list")
            return
        }
        destinations += [.listItem(Self.markdown, span: try #require(list.items[0].span)), .listItem(Self.markdown, span: try #require(nested.items[1].span))]
        var replacements: [String] = []
        for destination in destinations {
            let result = try self.linkAndResolve(workspace, to: destination)
            let replacement = try #require(result.creation.edits.first?.edit.replacement)
            replacements.append(replacement.replacingOccurrences(of: result.creation.id, with: "ID"))
            #expect(result.target.file == Self.markdown)
        }
        #expect(replacements == [" <!-- id: ID -->", " <!-- id: ID -->", "<!-- id: ID -->\n", "<!-- id: ID -->\n", " <!-- id: ID -->", " <!-- id: ID -->"])
    }

    @Test
    func nestedListsAndInnerParagraphsCantTakeAComment() throws {
        let workspace = try self.workspace()
        let blocks = try #require(workspace.files[Self.markdown]?.document.blocks)
        guard case .list(let list) = blocks[2], case .paragraph(let inner) = list.items[0].blocks[0], case .list(let nested) = list.items[0].blocks[1] else {
            Issue.record("expected a list item with a paragraph and a nested list")
            return
        }
        for span in [inner.span, nested.span].compactMap({ $0 }) {
            #expect(workspace.createLink(to: .element(Self.markdown, span: span), in: Self.reader, at: .start, label: "", kind: .link) == nil)
        }
        let paragraphAsItem = LinkDestination.listItem(Self.markdown, span: try #require(blocks[1].span))
        #expect(workspace.createLink(to: paragraphAsItem, in: Self.reader, at: .start, label: "", kind: .link) == nil)
    }

    @Test
    func existingIDsAreReused() throws {
        var sources = Self.sources
        sources[Self.markdown] = "# Title <!-- id: t1 -->\n\nPara. <!-- id: p1 -->\n\n<!-- id: l0 -->\n- item <!-- id: i1 -->\n  - deep <!-- id: d1 -->\n\n<!-- id: c1 -->\n```\nx\n```\n"
        let workspace = try self.workspace(sources)
        let blocks = try #require(workspace.files[Self.markdown]?.document.blocks)
        guard case .list(let list) = blocks[2], case .list(let nested) = list.items[0].blocks[1] else {
            Issue.record("expected nested lists")
            return
        }
        let elements: [LinkDestination] = blocks.compactMap(\.span).map { .element(Self.markdown, span: $0) }
        let items: [LinkDestination] = [list.items[0].span, nested.items[0].span].compactMap { $0 }.map { .listItem(Self.markdown, span: $0) }
        let ids = (elements + items).compactMap { workspace.createLink(to: $0, in: Self.reader, at: .start, label: "", kind: .link) }
        #expect(ids.map(\.id) == ["t1", "p1", "l0", "c1", "i1", "d1"])
        #expect(ids.allSatisfy { $0.edits.count == 1 } == true)
    }

    @Test
    func documentsUseTheirIDOrPendingInsertion() throws {
        var sources = Self.sources
        sources[Self.key("plain.md")] = "# Plain\n"
        sources[Self.key("bad.md")] = "---\nid: [x]\n---\n"
        let workspace = try self.workspace(sources)
        let known = try #require(workspace.createLink(to: .document(Self.markdown), in: Self.reader, at: .start, label: "", kind: .link))
        #expect(known.id == "md-doc")
        #expect(known.edits.count == 1)
        let pending = try #require(workspace.createLink(to: .document(Self.key("plain.md")), in: Self.reader, at: .start, label: "", kind: .link))
        #expect(pending.edits.map(\.file) == [Self.key("plain.md"), Self.reader])
        #expect(workspace.createLink(to: .document(Self.key("bad.md")), in: Self.reader, at: .start, label: "", kind: .link) == nil)
        #expect(workspace.createLink(to: .document(Self.key("none.md")), in: Self.reader, at: .start, label: "", kind: .link) == nil)
        #expect(workspace.createLink(to: .element(Self.key("none.md"), span: SourceSpan(start: .start, end: .start)), in: Self.reader, at: .start, label: "", kind: .link) == nil)
        #expect(workspace.createLink(to: .document(Self.markdown), in: Self.key("none.md"), at: .start, label: "", kind: .link) == nil)
    }

    @Test(arguments: [
        (Self.orgReader, "", LinkKind.link, "[[id:md-doc]]"),
        (Self.orgReader, "Doc", LinkKind.link, "[[id:md-doc][Doc]]"),
        (Self.orgReader, "Doc", LinkKind.transclusion, "#+TRANSCLUDE: [[id:md-doc][Doc]]\n"),
        (Self.reader, "Doc", LinkKind.link, "[Doc](id:md-doc)"),
        (Self.reader, "", LinkKind.transclusion, "[](id:md-doc) <!-- transclude -->\n")
    ])
    func linkTextPerFormat(file: FileKey, label: String, kind: LinkKind, expected: String) throws {
        let creation = try #require(try self.workspace().createLink(to: .document(Self.markdown), in: file, at: .start, label: label, kind: kind))
        #expect(creation.text == expected)
    }

    @Test
    func excerptsShortenEveryBlockAndInlineKind() {
        let link = Link(rawDestination: "x", label: [.text("label")])
        let image = Image(rawSource: "i.png", altText: [.text("alt")])
        let inlines: [Inline] = [
            .text("ab"), .code("cd"), .emphasis([.text("ef")]), .strong([.text("gh")]), .underline([.text("ij")]),
            .strikethrough([.text("kl")]), .link(link), .image(image), .lineBreak(nil), .raw(RawInline(format: .markdown, text: "<b>"))
        ]
        // 21 grapheme clusters of inline text, 4 of code, 1 of table, then the quote gets 5.
        let blocks: [Block] = [
            .paragraph(Paragraph(inlines: inlines)),
            .codeBlock(CodeBlock(text: "code")),
            .table(Table(rows: [TableRow(.cells([TableCell(inlines: [.text("t")])]))])),
            .thematicBreak(nil),
            .quote([.paragraph(Paragraph(inlines: [.text("quoted")]))]),
            .paragraph(Paragraph(inlines: [.text("dropped")]))
        ]
        let shorten = { (length: Int) in
            var budget = length
            return Workspace.truncated(blocks, budget: &budget) { block, _ in
                return TransclusionExpansion(target: .unresolved(.notFound), status: .unresolved(.notFound), displayMode: block.displayMode ?? .full)
            }
        }
        let full = shorten(31)
        #expect(full.blocks.count == 5)
        guard case .quote(let quoted) = full.blocks[4], case .paragraph(let inner) = quoted[0] else {
            Issue.record("expected a quote")
            return
        }
        #expect(inner.inlines == [.text("quote")])
        #expect(shorten(Workspace.unlimited).blocks == blocks)
    }

    @Test
    func transclusionsAreFoundInQuotes() {
        let transclusion = TransclusionBlock(link: Link(rawDestination: "x", label: []))
        #expect(Workspace.transclusions(in: [.quote([.transclusion(transclusion)])]) == [transclusion])
    }

    @Test
    func excerptsDropExpansionsOfCutBlocks() {
        let transclusion = Block.transclusion(TransclusionBlock(link: Link(rawDestination: "x", label: [])))
        let expansion = TransclusionExpansion(target: .unresolved(.notFound), status: .unresolved(.notFound), displayMode: .full)
        let list = Block.list(ListBlock(kind: .unordered, items: [ListItem(blocks: [.paragraph(Paragraph(inlines: [.text("abc")]))]), ListItem(blocks: [transclusion])]))
        let blocks = [.paragraph(Paragraph(inlines: [.text("ab")])), list, transclusion]
        for (length, count, nested) in [(4, 2, 0), (6, 3, 2)] {
            var budget = length
            let result = Workspace.truncated(blocks, budget: &budget) { _, _ in return expansion }
            #expect(result.blocks.count == count)
            #expect(result.nested.count == nested)
        }
    }
}
