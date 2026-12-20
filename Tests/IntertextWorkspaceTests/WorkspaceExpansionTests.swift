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
