import IntertextCore
import IntertextIndex
import Testing

@testable import IntertextWorkspace

/// Every link a plan writes is read back as the link it was meant to be, or there is no plan.
struct LinkRoundTripTests {

    private static func key(_ path: String, root: String = "notes") -> FileKey {
        return FileKey(root: root, path: path)
    }

    private static let org = Self.key("reader.org")
    private static let markdown = Self.key("reader.md")

    private static func workspace(_ sources: [FileKey: String], makeID: @escaping @Sendable () -> String = { "new" }) throws -> Workspace {
        var workspace = Workspace(makeID: makeID)
        for (file, source) in sources.sorted(by: { $0.key < $1.key }) {
            try workspace.update(file: file, source: source)
        }
        return workspace
    }

    private static func applying(_ edits: [FileEdit], to sources: [FileKey: String]) throws -> [FileKey: String] {
        var edited = sources
        for edit in edits.sorted(by: { $0.edit.range.start.utf8Offset > $1.edit.range.start.utf8Offset }) {
            let source = try #require(edited[edit.file])
            edited[edit.file] = try #require(edit.edit.applied(to: source))
        }
        return edited
    }

    private static func heading(_ workspace: Workspace, _ file: FileKey, _ index: Int = 0) throws -> LinkDestination {
        let spans = try #require(workspace.files[file]).document.blocks.compactMap { block -> SourceSpan? in
            guard case .heading(let heading) = block else {
                return nil
            }
            return heading.span
        }
        return .element(file, span: spans[index])
    }

    // MARK: - Labels and IDs

    @Test(arguments: [
        ("part ] end", true, true), ("see [1] now", true, true), ("Größe (2)", true, true), ("a]]b", false, false), ("ends]", false, false), ("two\n\nparagraphs", false, false),
        ("a](b", true, false), ("", true, true)
    ])
    func labelsAreWrittenOnlyWhenTheyComeBack(label: String, inOrg: Bool, inMarkdown: Bool) throws {
        let target = Self.key("t.org")
        let sources: [FileKey: String] = [target: ":PROPERTIES:\n:ID: t\n:END:\n", Self.org: ":PROPERTIES:\n:ID: r\n:END:\n", Self.markdown: "---\nid: m\n---\n"]
        for (file, isPossible) in [(Self.org, inOrg), (Self.markdown, inMarkdown)] {
            for kind in [LinkKind.link, .transclusion] {
                let workspace = try Self.workspace(sources)
                let creation = workspace.createLink(to: .document(target), in: file, at: .start, label: label, kind: kind)
                // Markdown reads balanced brackets only.
                let isWritten = file == Self.markdown && label == "part ] end" ? false : isPossible
                #expect((creation != nil) == isWritten, "\(file.path) \(label)")
                guard let creation = creation else {
                    continue
                }
                let after = try Self.workspace([target: ":PROPERTIES:\n:ID: t\n:END:\n", file: creation.text])
                #expect(after.index.links(from: file).map(\.target.file) == [target])
                #expect(after.index.links(from: file).first?.label ?? "" == label)
                #expect(after.index.links(from: file).first?.kind == kind)
            }
        }
    }

    /// A link can go on in the next line, but org's transclusions are one line.
    @Test
    func aLabelOfTwoLinesIsNoTransclusionInOrg() throws {
        let target = Self.key("t.org")
        let workspace = try Self.workspace([target: ":PROPERTIES:\n:ID: t\n:END:\n", Self.org: ""])
        #expect(workspace.createLink(to: .document(target), in: Self.org, at: .start, label: "two\nlines", kind: .link)?.text == "[[id:t][two\nlines]]")
        #expect(workspace.createLink(to: .document(target), in: Self.org, at: .start, label: "two\nlines", kind: .transclusion) == nil)
    }

    /// Every ID an element can have can be linked to, in both formats.
    @Test(arguments: ["hi)", "a(b", "(x)", "a\\", "unique::id", "grün"])
    func anyIDCanBeLinkedTo(id: String) throws {
        let target = Self.key("t.org")
        var sources: [FileKey: String] = [target: "* H\n:PROPERTIES:\n:ID: \(id)\n:END:\n", Self.org: ":PROPERTIES:\n:ID: r\n:END:\n", Self.markdown: "---\nid: m\n---\n"]
        let workspace = try Self.workspace(sources)
        for file in [Self.org, Self.markdown] {
            let creation = try #require(workspace.createLink(to: try Self.heading(workspace, target), in: file, at: .start, label: "go", kind: .link))
            #expect(creation.id == id)
            sources[file] = creation.text
            #expect(try Self.workspace(sources).index.links(from: file).map(\.target.file) == [target])
        }
    }

    // MARK: - Unusable IDs

    /// Another `:ID:` beside one that can't be used doesn't help, so there is no link and no edit.
    @Test(arguments: [
        ("t.org", "* H\n:PROPERTIES:\n:ID: bad id\n:END:\n"), ("t.org", "* H\n:PROPERTIES:\n:ID:\n:END:\n"), ("t.org", "* H\n:PROPERTIES:\n:ID: a\n:ID: b\n:END:\n"),
        ("t.org", "* H\n:PROPERTIES:\n:ID: same\n:END:\n* I\n:PROPERTIES:\n:ID: same\n:END:\n"), ("t.md", "# H <!-- id: bad id -->\n")
    ])
    func headingsWithUnusableIDsGetNoLink(path: String, source: String) throws {
        let target = Self.key(path)
        let workspace = try Self.workspace([target: source, Self.org: ""])
        #expect(workspace.createLink(to: try Self.heading(workspace, target), in: Self.org, at: .start, label: "x", kind: .link) == nil)
    }

    /// The new ID belongs to the heading that was asked for, among twins and other blocks.
    @Test(arguments: [0, 1, 2])
    func eachOfSeveralEqualHeadingsGetsItsOwnID(index: Int) throws {
        let target = Self.key("t.org")
        let source = ":PROPERTIES:\n:ID: t\n:END:\n| a |\n\n* H\nText\n- one\n  - two\n* H\n:PROPERTIES:\n:X: y\n:END:\n#+begin_src c\nx\n#+end_src\n* H\nSCHEDULED: <2026-12-30 Wed>\n"
        let sources: [FileKey: String] = [target: source, Self.org: ":PROPERTIES:\n:ID: r\n:END:\n"]
        let workspace = try Self.workspace(sources)
        let creation = try #require(workspace.createLink(to: try Self.heading(workspace, target, index), in: Self.org, at: .start, label: "x", kind: .link))
        let after = try Self.workspace(try Self.applying(creation.edits, to: sources))
        let headings = try #require(after.files[target]).document.blocks.compactMap { block -> String? in
            guard case .heading(let heading) = block else {
                return nil
            }
            return heading.id ?? "-"
        }
        #expect(headings.firstIndex(of: "new") == index)
        #expect(headings.filter { $0 == "new" }.count == 1)
    }

    @Test
    func aDocumentWhoseIDIsClaimedTwiceGetsNoLink() throws {
        let source = ":PROPERTIES:\n:ID: same\n:END:\n"
        let workspace = try Self.workspace([Self.key("a.org"): source, Self.key("b.org"): source, Self.org: ""])
        #expect(workspace.createLink(to: .document(Self.key("a.org")), in: Self.org, at: .start, label: "x", kind: .link) == nil)
    }

    /// A generated ID that is taken already would lead somewhere else.
    @Test
    func aGeneratedIDThatIsTakenIsNotUsed() throws {
        let taken: [FileKey: String] = [
            Self.key("a.org"): ":PROPERTIES:\n:ID: new\n:END:\n", Self.key("t.org"): ":PROPERTIES:\n:ID: t\n:END:\n* H\n", Self.key("t.py"): "x = 1\n",
            Self.org: ":PROPERTIES:\n:ID: r\n:END:\n"
        ]
        let workspace = try Self.workspace(taken)
        #expect(workspace.createLink(to: try Self.heading(workspace, Self.key("t.org")), in: Self.org, at: .start, label: "x", kind: .link) == nil)
        #expect(workspace.createLink(to: .document(Self.key("t.py")), in: Self.org, at: .start, label: "x", kind: .link) == nil)
    }

    // MARK: - Moves

    /// The target of `[[file:t.org][go]]` and `[go](t.org)` moves; the links follow.
    @Test(arguments: [
        ("B].org", LinkUpdateReason.rewritePath), ("a [1].org", .rewritePath), ("C::D.org", .convertToID), ("mit Leerzeichen.org", .rewritePath), ("größe.org", .rewritePath),
        ("a\\b.org", .rewritePath),
        ("sub/x(1).org", .rewritePath)
    ])
    func linksFollowAMoveToAnyName(name: String, inOrg: LinkUpdateReason) throws {
        let (old, new) = (Self.key("t.org"), Self.key(name))
        let sources: [FileKey: String] = [
            old: ":PROPERTIES:\n:ID: hi)\n:END:\n* Kopf\n", Self.org: ":PROPERTIES:\n:ID: r\n:END:\n[[file:t.org][go]] [[./t.org]] [[file:t.org::*Kopf]]\n",
            Self.markdown: "---\nid: m\n---\n[go](t.org) [go](<file:t.org>)\n"
        ]
        let plan = try Self.workspace(sources).planMove(from: old, to: new)
        #expect(plan.updates.filter { $0.link.source == Self.org }.map(\.reason) == [inOrg, inOrg, inOrg])
        #expect(plan.updates.filter { $0.link.source == Self.markdown }.allSatisfy { $0.reason == .rewritePath } == true)
        var moved = sources
        moved[new] = moved.removeValue(forKey: old)
        let after = try Self.workspace(try Self.applying(plan.idInsertions + plan.updates.flatMap(\.edits), to: moved))
        #expect(after.index.brokenLinks.isEmpty == true)
        #expect(after.index.links(from: Self.org).count == 3)
        #expect(after.index.links(from: Self.markdown).count == 2)
        #expect(after.index.backlinks(to: new).count == 5)
        #expect(after.index.links(from: Self.org).first?.label == "go")
    }

    /// Across roots the ID is written as each format needs it.
    @Test
    func anIDWithParenthesesFollowsAcrossRoots() throws {
        let (old, new) = (Self.key("t.org"), Self.key("t.org", root: "other"))
        let sources: [FileKey: String] = [old: ":PROPERTIES:\n:ID: hi)\n:END:\n", Self.markdown: "---\nid: m\n---\n[go](t.org)\n"]
        let plan = try Self.workspace(sources).planMove(from: old, to: new)
        #expect(plan.updates.flatMap(\.edits).map(\.edit.replacement) == ["<id:hi)>"])
    }
}
