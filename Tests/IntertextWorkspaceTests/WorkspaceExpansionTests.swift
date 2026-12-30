import IntertextCore
import IntertextIndex
import Testing

@testable import IntertextWorkspace

/// Transclusion expansion: target content, selection, nesting, and excerpts.
struct WorkspaceExpansionTests {

    private static func key(_ path: String) -> FileKey {
        return FileKey(root: "notes", path: path)
    }

    private static let sources: [String: String] = [
        "design.md": """
        ---
        id: design
        ---
        # Typography <!-- id: typo -->

        Intro text.

        ## Fonts

        Use Iowan.

        # Spacing

        Leading. <!-- id: lead -->

        - item one <!-- id: item1 -->
        - item two

        """,
        "plan.org": "#+NAME: rules\nRule text here.\n\n* Phase\nBody line 1\nBody line 2\nBody line 3\n",
        "frag.md": "<!-- id: f1 -->\n- [Two](id:f2) <!-- transclude -->\n\nSecond paragraph. <!-- id: f2 -->\n",
        "a.md": "[B](b.md) <!-- transclude -->\n",
        "b.md": "[A](a.md) <!-- transclude -->\n",
        "c1.md": "[C2](c2.md) <!-- transclude -->\n",
        "c2.md": "[C3](c3.md) <!-- transclude -->\n",
        "c3.md": "End.\n",
        "empty.md": "",
        "reader.md": "x\n",
        "reader.org": "x\n"
    ]

    private func workspace() throws -> Workspace {
        var workspace = Workspace(makeID: { return "new" })
        for (path, source) in Self.sources {
            try workspace.update(file: Self.key(path), source: source)
        }
        return workspace
    }

    /// Expands the transclusion written as `source` in `file`.
    private func expand(_ source: String, in path: String = "reader.md", depthLimit: Int = 8) throws -> TransclusionExpansion {
        var workspace = try self.workspace()
        let file = Self.key(path)
        try workspace.update(file: file, source: source)
        let blocks = try #require(workspace.files[file]?.document.blocks)
        let transclusion = try #require(Workspace.transclusions(in: blocks).first)
        return workspace.expand(transclusion, in: file, depthLimit: depthLimit)
    }

    /// The visible text of each top-level block, for compact comparisons.
    private func texts(_ blocks: [Block]) -> [String] {
        return blocks.map { block in
            switch block {
                case .heading(let heading):
                    return "# " + Self.plain(heading.title)
                case .paragraph(let paragraph):
                    return Self.plain(paragraph.inlines)
                case .list(let list):
                    return "- " + String(list.items.count)
                case .codeBlock(let code):
                    return "code " + code.text
                default:
                    return "other"
            }
        }
    }

    private static func plain(_ inlines: [Inline]) -> String {
        return inlines.map { inline in
            if case .text(let text) = inline {
                return text
            }
            return ""
        }.joined()
    }

    @Test
    func wholeDocument() throws {
        let expansion = try self.expand("[D](design.md) <!-- transclude -->\n")
        #expect(expansion.status == .expanded)
        #expect(expansion.displayMode == .full)
        #expect(self.texts(expansion.blocks) == ["# Typography", "Intro text.", "# Fonts", "Use Iowan.", "# Spacing", "Leading.", "- 2"])
    }

    @Test
    func headingSubtreeByIDStopsAtTheNextHeadingOfTheSameLevel() throws {
        let expansion = try self.expand("[T](id:typo) <!-- transclude -->\n")
        #expect(self.texts(expansion.blocks) == ["# Typography", "Intro text.", "# Fonts", "Use Iowan."])
        guard case .section = expansion.target else {
            Issue.record("expected a section target")
            return
        }
    }

    @Test
    func anchorSubtreeWithOnlyContents() throws {
        let expansion = try self.expand("[S](design.md#spacing) <!-- transclude only-contents -->\n")
        #expect(self.texts(expansion.blocks) == ["Leading.", "- 2"])
    }

    @Test
    func fragmentsAndListItems() throws {
        #expect(self.texts(try self.expand("[L](id:lead) <!-- transclude -->\n").blocks) == ["Leading."])
        #expect(self.texts(try self.expand("[I](id:item1) <!-- transclude -->\n").blocks) == ["- 1"])
    }

    @Test
    func orgNamedBlockAndLineSelection() throws {
        let named = try self.expand("#+TRANSCLUDE: [[file:plan.org::rules]]\n", in: "reader.org")
        #expect(self.texts(named.blocks) == ["Rule text here."])
        let lines = try self.expand("#+TRANSCLUDE: [[file:plan.org::*Phase]] :only-contents :lines 2-3\n", in: "reader.org")
        #expect(self.texts(lines.blocks) == ["Body line 2\nBody line 3"])
    }

    @Test
    func onlyContentsIgnoresNonHeadingTargets() throws {
        #expect(self.texts(try self.expand("[L](id:lead) <!-- transclude only-contents -->\n").blocks) == ["Leading."])
    }

    @Test
    func emptyDocumentsHaveNoContent() throws {
        let expansion = try self.expand("[E](empty.md) <!-- transclude -->\n")
        #expect(expansion.status == .expanded)
        #expect(expansion.blocks.isEmpty == true)
    }

    @Test
    func nestedTransclusionsOfOtherFragmentsAreNotCycles() throws {
        let expansion = try self.expand("[One](id:f1) <!-- transclude -->\n")
        #expect(expansion.nested.map(\.status) == [.expanded])
        #expect(self.texts(expansion.nested[0].blocks) == ["Second paragraph."])
    }

    @Test
    func cyclesStopWithAWarning() throws {
        let expansion = try self.expand("[A](a.md) <!-- transclude -->\n")
        let inner = try #require(expansion.nested.first?.nested.first)
        #expect(expansion.status == .expanded)
        #expect(inner.status == .cycle)
        #expect(inner.diagnostics.map(\.severity) == [.warning])
    }

    @Test
    func depthLimit() throws {
        let expansion = try self.expand("[C1](c1.md) <!-- transclude -->\n", depthLimit: 1)
        let inner = try #require(expansion.nested.first)
        #expect(inner.status == .depthLimit)
        #expect(inner.diagnostics.first?.message.contains("deeper than 1") == true)
    }

    @Test
    func unresolvedAndExternalTargets() throws {
        #expect(try self.expand("[G](gone.md) <!-- transclude -->\n").status == .unresolved(.notFound))
        let web = try self.expand("[W](https://example.com) <!-- transclude -->\n")
        #expect(web.status == .externalURL)
        #expect(web.diagnostics.map(\.severity) == [.warning])
    }

    @Test
    func handBuiltTransclusionsWithoutAnAddressDontResolve() throws {
        let transclusion = TransclusionBlock(link: Link(rawDestination: "x", label: []))
        #expect(try self.workspace().expand(transclusion, in: Self.key("reader.md")).status == .unresolved(.notFound))
    }

    @Test
    func excerptsCountVisibleText() throws {
        let expansion = try self.expand("[D](design.md) <!-- transclude excerpt 12 -->\n")
        #expect(self.texts(expansion.blocks) == ["# Typography", "In"])
        let first = try self.expand("[D](design.md) <!-- transclude excerpt -->\n")
        #expect(self.texts(first.blocks) == ["# Typography"])
    }

    @Test
    func excerptsShortenNestedExpansions() throws {
        let expansion = try self.expand("[One](id:f1) <!-- transclude excerpt 3 -->\n")
        #expect(self.texts(expansion.nested.first?.blocks ?? []) == ["Sec"])
    }

    /// The visible text of an expansion, with nested ones where they appear.
    private func visible(_ expansion: TransclusionExpansion) -> String {
        var nested = ArraySlice(expansion.nested)
        return self.visible(expansion.blocks, nested: &nested)
    }

    private func visible(_ blocks: [Block], nested: inout ArraySlice<TransclusionExpansion>) -> String {
        var text = ""
        for block in blocks {
            switch block {
                case .list(let list):
                    for item in list.items {
                        text += self.visible(item.blocks, nested: &nested)
                    }
                case .quote(let quoted):
                    text += self.visible(quoted, nested: &nested)
                case .transclusion:
                    text += self.visible(nested.removeFirst())
                case .table(let table):
                    text += table.rows.flatMap(\.cells).map(\.inlines.plainText).joined()
                default:
                    text += Document(blocks: [block]).plainText
            }
        }
        return text
    }

    private func expansion(of source: String, excerpt length: Int?, others: [String: String] = [:]) throws -> TransclusionExpansion {
        var workspace = try self.workspace()
        for (path, other) in others.merging(["target.org": source], uniquingKeysWith: { $1 }) {
            try workspace.update(file: Self.key(path), source: other)
        }
        let reader = Self.key("reader.org")
        try workspace.update(file: reader, source: "#+TRANSCLUDE: [[file:target.org]]\n")
        let blocks = try #require(workspace.files[reader]?.document.blocks)
        let transclusion = try #require(Workspace.transclusions(in: blocks).first)
        return workspace.expand(transclusion, in: reader) { block in
            return block == transclusion ? length.map { .excerpt(maxLength: $0) } ?? .full : block.displayMode ?? .full
        }
    }

    /// A table is cut in the cell where the text runs out, and keeps the columns of that row.
    @Test
    func excerptsCutTables() throws {
        let table = "| long cell value | b |\n|---+---|\n| | \u{1F469}\u{200D}\u{1F4BB}\u{E9}x |\n| last | row |\n"
        let rows = { (length: Int) throws -> [[String]?] in
            guard case .table(let table)? = try self.expansion(of: table, excerpt: length).blocks.first else {
                return []
            }
            return table.rows.map { $0.content == .rule ? nil : $0.cells.map(\.inlines.plainText) }
        }
        #expect(try rows(2) == [["lo", ""]])
        #expect(try rows(15) == [["long cell value", ""]])
        #expect(try rows(16) == [["long cell value", "b"]])
        // An emoji of several scalars is one character, and an empty cell costs nothing.
        #expect(try rows(17) == [["long cell value", "b"], nil, ["", "\u{1F469}\u{200D}\u{1F4BB}"]])
        #expect(try rows(20) == [["long cell value", "b"], nil, ["", "\u{1F469}\u{200D}\u{1F4BB}\u{E9}x"], ["l", ""]])
        #expect(try rows(26).count == 4)
        #expect(try rows(0).isEmpty == true)
    }

    /// Whatever the content is, an excerpt shows the beginning of the text, as much of it as it says.
    @Test
    func excerptsShowTheBeginningOfTheText() throws {
        let others = [
            "inner.org": "Innen *fett*\n\n| eins | zwei |\n| drei |\n\n#+TRANSCLUDE: [[file:deep.org]]\n\nEnde innen\n", "deep.org": "Tief\n\n- a\n- b\n",
            "list.md": "- [D](deep.org) <!-- transclude -->\n- zwei\n"
        ]
        let pieces = [
            "Vor der Tabelle", "| a | \u{1F600}\u{E9} |\n|---+---|\n| | breite Zelle |", "- Punkt\n- zwei", "#+TRANSCLUDE: [[file:list.md]]", "#+BEGIN_QUOTE\nZitat\n#+END_QUOTE",
            "#+TRANSCLUDE: [[file:inner.org]]", "Nach allem\n"
        ]
        let source = pieces.joined(separator: "\n\n")
        let whole = self.visible(try self.expansion(of: source, excerpt: nil, others: others))
        #expect(whole.contains("Tief") == true && whole.hasSuffix("Nach allem") == true)
        for length in 0 ... whole.count + 2 {
            let excerpt = self.visible(try self.expansion(of: source, excerpt: length, others: others))
            #expect(excerpt == String(whole.prefix(length)), "\(length)")
        }
    }

    /// Whole lines are the exception, and an excerpt inside another one keeps to both lengths.
    @Test
    func codeLinesStayWholeAndNestedExcerptsKeepBothLengths() throws {
        let code = "#+BEGIN_SRC swift\nlet a = 1\nlet b = 2\n#+END_SRC\n\nDanach\n"
        guard case .codeBlock(let block)? = try self.expansion(of: code, excerpt: 2).blocks.first else {
            Issue.record("expected a code block")
            return
        }
        #expect(block.text == "let a = 1\n")
        #expect(try self.expansion(of: code, excerpt: 9).blocks.count == 1)
        let others = ["inner.org": "Innen ist viel\n"]
        let nested = "#+TRANSCLUDE: [[file:inner.org]] :intertext-display excerpt 5\n\nAussen\n"
        for (length, text) in [(3, "Inn"), (5, "Innen"), (8, "InnenAus"), (99, "InnenAussen")] {
            #expect(self.visible(try self.expansion(of: nested, excerpt: length, others: others)) == text)
        }
    }

    /// What an excerpt doesn't get to is never read: it could be long, or many documents deep.
    @Test
    func transclusionsBehindTheExcerptArentExpanded() throws {
        var workspace = try self.workspace()
        let source = "Text\n\n[P](plan.org) <!-- transclude -->\n\n- [P](plan.org) <!-- transclude -->\n"
        try workspace.update(file: Self.key("target.md"), source: source)
        let reader = Self.key("reader.org")
        try workspace.update(file: reader, source: "#+TRANSCLUDE: [[file:target.md]]\n")
        let blocks = try #require(workspace.files[reader]?.document.blocks)
        let transclusion = try #require(Workspace.transclusions(in: blocks).first)
        for (length, count) in [(0, 0), (4, 0), (5, 1), (500, 2)] {
            var expanded = 0
            let expansion = workspace.expand(transclusion, in: reader) { block in
                expanded += block == transclusion ? 0 : 1
                return block == transclusion ? .excerpt(maxLength: length) : .full
            }
            #expect(expanded == count, "\(length)")
            #expect(expansion.nested.count == count)
        }
    }

    @Test
    func callersChooseDisplayModes() throws {
        var workspace = try self.workspace()
        let file = Self.key("reader.md")
        try workspace.update(file: file, source: "[One](id:f1) <!-- transclude -->\n")
        let blocks = try #require(workspace.files[file]?.document.blocks)
        let transclusion = try #require(Workspace.transclusions(in: blocks).first)
        let expansion = workspace.expand(transclusion, in: file, displayMode: { _ in return .blockQuote })
        #expect(expansion.displayMode == .blockQuote)
        #expect(expansion.nested.first?.displayMode == .blockQuote)
    }
}
