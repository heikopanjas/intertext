import IntertextCode
import IntertextCore
import IntertextIndex
import Testing

@testable import IntertextWorkspace

/// Plain text and source code files: indexed by key, identified only by an opt-in marker.
struct WorkspaceCodeTests {

    private static func key(_ path: String, root: String = "notes") -> FileKey {
        return FileKey(root: root, path: path)
    }

    private static let reader = Self.key("reader.md")
    private static let tool = Self.key("tool.py")
    private static let notes = Self.key("notes.txt")
    private static let swift = Self.key("lib/tool.swift")

    private static let sources: [FileKey: String] = [
        Self.reader: "---\nid: reader\n---\n[t](tool.py) [n](notes.txt) [s](id:swift-tool)\n",
        Self.tool: "#!/usr/bin/env python3\r\nprint(1)\r\nprint(2)\r\nprint(3)\r\n",
        Self.notes: "* not a heading\n[[not a link]]\n  kept   \n",
        Self.swift: "// intertext-id: swift-tool\nlet a = 1\n",
        Self.key("bad.swift"): "// intertext-id: two words\n",
        Self.key("data.json"): "{}\n"
    ]

    /// A workspace whose generated IDs are `new-1`, `new-2`, … in order.
    private func workspace(_ sources: [FileKey: String] = Self.sources) throws -> Workspace {
        let counter = Counter()
        var workspace = Workspace(makeID: { return "new-\(counter.next())" })
        for (file, source) in sources.sorted(by: { $0.key < $1.key }) {
            try workspace.update(file: file, source: source)
        }
        return workspace
    }

    @Test
    func textAndCodeAreIndexedByKeyWithoutProvisionalIDs() throws {
        let workspace = try self.workspace()
        #expect(workspace.files[Self.tool]?.tree == .code(Self.sources[Self.tool] ?? "", language: try #require(LanguageTable().language(id: "python"))))
        #expect(workspace.files[Self.notes]?.tree == .text(Self.sources[Self.notes] ?? ""))
        #expect(workspace.files[Self.tool]?.document.id == nil)
        #expect(
            workspace.files[Self.notes]?.document.blocks == [
                .verbatim(VerbatimBlock(text: Self.sources[Self.notes] ?? "", span: workspace.files[Self.notes]?.document.blocks.first?.span))
            ])
        #expect(workspace.idInsertions.isEmpty == true)
        #expect(workspace.index.backlinks(to: Self.tool).map(\.source) == [Self.reader])
        #expect(workspace.index.backlinks(to: Self.notes).map(\.source) == [Self.reader])
        #expect(workspace.index.links(from: Self.notes).isEmpty == true)
    }

    @Test
    func markerIDsResolveAndUnusableOnesAreReported() throws {
        let workspace = try self.workspace()
        #expect(workspace.files[Self.swift]?.document.id == "swift-tool")
        #expect(workspace.index.links(from: Self.reader).compactMap(\.target.file) == [Self.tool, Self.notes, Self.swift])
        #expect(workspace.diagnostics(for: Self.key("bad.swift")).map(\.severity) == [.error])
    }

    @Test
    func linkingToCodeInsertsAMarkerOnRequest() throws {
        var workspace = try self.workspace()
        let creation = try #require(workspace.createLink(to: .document(Self.tool), in: Self.reader, at: .start, label: "Tool", kind: .link))
        #expect(creation.id == "new-1")
        #expect(creation.edits.map(\.file) == [Self.tool, Self.reader])
        let marker = try #require(creation.edits.first)
        #expect(marker.edit.range.start.utf8Offset == 24)
        #expect(marker.edit.replacement == "# intertext-id: new-1\r\n")

        let source = try #require(marker.edit.applied(to: Self.sources[Self.tool] ?? ""))
        try workspace.update(file: Self.tool, source: source)
        #expect(workspace.files[Self.tool]?.document.id == "new-1")
        #expect(workspace.createLink(to: .document(Self.tool), in: Self.reader, at: .start, label: "", kind: .link)?.edits.count == 1)
    }

    @Test
    func filesThatCantCarryAMarkerGetNoLink() throws {
        let workspace = try self.workspace()
        for file in [Self.notes, Self.key("data.json"), Self.key("bad.swift")] {
            #expect(workspace.createLink(to: .document(file), in: Self.reader, at: .start, label: "", kind: .link) == nil)
        }
        let span = try #require(workspace.files[Self.tool]?.document.blocks.first?.span)
        #expect(workspace.createLink(to: .element(Self.tool, span: span), in: Self.reader, at: .start, label: "", kind: .link) == nil)
        let textSpan = try #require(workspace.files[Self.notes]?.document.blocks.first?.span)
        #expect(workspace.createLink(to: .element(Self.notes, span: textSpan), in: Self.reader, at: .start, label: "", kind: .link) == nil)
    }

    /// A marker above these would be shown to the reader of the page, or hide what has to come first.
    @Test(arguments: [
        ("app.php", "<?php\necho 1;\n", false), ("page.php", "<h1>x</h1>\n<?php echo 1; ?>\n", false),
        ("Package.swift", "// swift-tools-version: 6.0\nimport PackageDescription\n", false),
        ("Package.swift", "//swift-tools-version:5.9\n", false), ("a.swift", "import Foundation\n", true), ("empty.swift", "", true),
        ("Dockerfile", "# syntax=docker/dockerfile:1\nFROM x\n", false),
        ("Dockerfile", "FROM x\n", true), ("a.tex", "%&latex\n", false), ("run.sh", "#!/bin/sh\necho\n", true), ("a.py", "#!/usr/bin/env python\n# -*- coding: utf-8 -*-\nx = 1\n", true)
    ])
    func markersOnlyGoWhereTheyAreSafe(path: String, source: String, isSafe: Bool) throws {
        let file = Self.key(path)
        let workspace = try self.workspace([file: source, Self.reader: "---\nid: r\n---\n"])
        let creation = workspace.createLink(to: .document(file), in: Self.reader, at: .start, label: "x", kind: .link)
        #expect((creation != nil) == isSafe)
        guard let creation = creation, let edit = creation.edits.first else {
            return
        }
        let marked = try #require(edit.edit.applied(to: source))
        #expect(marked.hasPrefix("#!") == source.hasPrefix("#!"))
        #expect(try self.workspace([file: marked]).files[file]?.document.id == creation.id)
    }

    /// One that is there already still counts.
    @Test
    func aMarkerSomeoneWroteIsRead() throws {
        let file = Self.key("app.php")
        let workspace = try self.workspace([file: "// intertext-id: php\n<?php\n", Self.reader: "---\nid: r\n---\n"])
        #expect(workspace.createLink(to: .document(file), in: Self.reader, at: .start, label: "x", kind: .link)?.id == "php")
    }

    @Test
    func linksArentInsertedIntoTextOrCode() throws {
        let workspace = try self.workspace()
        #expect(workspace.createLink(to: .document(Self.reader), in: Self.tool, at: .start, label: "", kind: .link) == nil)
        #expect(workspace.createLink(to: .document(Self.reader), in: Self.notes, at: .start, label: "", kind: .link) == nil)
    }

    @Test
    func movingCodeAcrossRootsInsertsOneMarker() throws {
        let sources: [FileKey: String] = [Self.reader: "---\nid: reader\n---\n[a](tool.py) [b](./tool.py)\n", Self.tool: "print(1)\n"]
        let moved = Self.key("tool.py", root: "scripts")
        let plan = try self.workspace(sources).planMove(from: Self.tool, to: moved)
        #expect(plan.updates.map(\.reason) == [.convertToID, .convertToID])
        #expect(plan.updates.flatMap(\.edits).map(\.edit.replacement) == ["id:new-1", "id:new-1"])
        #expect(plan.idInsertions == [FileEdit(file: moved, edit: SourceEdit(range: SourceSpan(start: .start, end: .start), replacement: "# intertext-id: new-1\n"))])
    }

    @Test
    func transclusionsKeepCodeAndTextExact() throws {
        var workspace = try self.workspace()
        try workspace.update(file: Self.reader, source: "[t](tool.py) <!-- transclude lines 2-3 -->\n\n[n](notes.txt) <!-- transclude excerpt 8 -->\n")
        let blocks = try #require(workspace.files[Self.reader]?.document.blocks)
        let transclusions = Workspace.transclusions(in: blocks)
        let code = workspace.expand(transclusions[0], in: Self.reader)
        guard case .codeBlock(let block) = try #require(code.blocks.first) else {
            Issue.record("expected a code block")
            return
        }
        #expect(block.text == "print(1)\r\nprint(2)\r\n")
        #expect(block.language == "python")

        let text = workspace.expand(transclusions[1], in: Self.reader)
        guard case .verbatim(let verbatim) = try #require(text.blocks.first) else {
            Issue.record("expected a verbatim block")
            return
        }
        // Excerpts of text and code keep whole lines: the line that exhausts the budget stays.
        #expect(verbatim.text == "* not a heading\n")

        try workspace.update(file: Self.reader, source: "[t](tool.py) <!-- transclude excerpt 30 -->\n")
        let excerpt = try #require(workspace.files[Self.reader].map { Workspace.transclusions(in: $0.document.blocks) }?.first)
        guard case .codeBlock(let lines) = try #require(workspace.expand(excerpt, in: Self.reader).blocks.first) else {
            Issue.record("expected a code block")
            return
        }
        #expect(lines.text == "#!/usr/bin/env python3\r\nprint(1)\r\n")
    }

    @Test
    func callersChooseTheLanguagesAndTextExtensions() throws {
        let table = LanguageTable(languages: [CodeLanguage(id: "lisp", extensions: ["el"], comment: CommentSyntax(prefix: ";;"))], plainTextExtensions: ["log"])
        var workspace = Workspace(languages: table, makeID: { return "x" })
        try workspace.update(file: Self.key("init.el"), source: ";; intertext-id: emacs\n")
        try workspace.update(file: Self.key("run.log"), source: "ok\n")
        #expect(workspace.files[Self.key("init.el")]?.document.id == "emacs")
        #expect(throws: WorkspaceError.unsupportedFormat(Self.key("a.txt"))) {
            try workspace.update(file: Self.key("a.txt"), source: "x")
        }
        #expect(throws: WorkspaceError.unsupportedFormat(Self.key("a.py"))) {
            try workspace.update(file: Self.key("a.py"), source: "x")
        }
    }
}
