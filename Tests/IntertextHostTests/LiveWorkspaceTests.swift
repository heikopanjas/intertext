import Foundation
import IntertextCore
import IntertextEditor
import IntertextHost
import IntertextIndex
import IntertextText
import IntertextWorkspace
import Testing

/// Roots, opening, and closing.
struct LiveWorkspaceTests {

    @Test
    func urlsMapToKeysInTheMostSpecificRoot() {
        let live = LiveWorkspace(roots: [WorkspaceRoot(name: "all", directory: URL(fileURLWithPath: "/ws")), WorkspaceRoot(name: "notes", directory: LiveFixture.notes)])
        #expect(live.fileKey(for: URL(fileURLWithPath: "/ws/notes/./d/a.md")) == FileKey(root: "notes", path: "d/a.md"))
        #expect(live.fileKey(for: URL(fileURLWithPath: "/ws/x.md")) == FileKey(root: "all", path: "x.md"))
        #expect(live.fileKey(for: URL(fileURLWithPath: "/elsewhere/a.md")) == nil)
        #expect(live.fileKey(for: LiveFixture.notes) == FileKey(root: "all", path: "notes"))
        #expect(live.url(for: FileKey(root: "notes", path: "d/a.md")) == URL(fileURLWithPath: "/ws/notes/d/a.md"))
        #expect(live.url(for: FileKey(root: "nope", path: "a.md")) == nil)
    }

    @Test
    func openingChecksTheRootTheFormatAndTheSession() throws {
        var live = LiveFixture.live()
        #expect(throws: HostError.outsideRoots(URL(fileURLWithPath: "/tmp/a.md"))) {
            try live.open(URL(fileURLWithPath: "/tmp/a.md"), text: "", version: nil)
        }
        #expect(throws: HostError.workspace(.unsupportedFormat(FileKey(root: "notes", path: "a.png")))) {
            try live.open(LiveFixture.url("a.png"), text: "", version: nil)
        }
        try live.open(LiveFixture.url("tool.py"), text: "print(1)\n", version: LiveFixture.v1)
        #expect(throws: HostError.edit(.documentAlreadyOpen(LiveFixture.url("tool.py")))) {
            try live.open(LiveFixture.url("tool.py"), text: "", version: nil)
        }
        let identity = live.session.documents[LiveFixture.url("tool.py")]?.identity
        #expect(identity?.format == .code)
        #expect(identity?.language == "python")
        #expect(live.workspace.files[FileKey(root: "notes", path: "tool.py")] != nil)
        #expect(live.diskVersion(of: LiveFixture.url("tool.py")) == LiveFixture.v1)
    }

    @Test
    func closingReturnsTheIndexToTheDisk() throws {
        var live = LiveFixture.live()
        let saved = LiveFixture.url("saved.md")
        let fresh = LiveFixture.url("fresh.md")
        try live.open(saved, text: "# Disk\n", version: LiveFixture.v1)
        try live.open(fresh, text: "# New\n", version: nil)
        _ = try live.apply([Transaction(document: saved, expectedRevision: .initial, replacements: [TextReplacement(range: 2 ..< 6, text: "Edited")])])
        live.updateIndex()
        #expect(live.workspace.files[FileKey(root: "notes", path: "saved.md")]?.tree.source == "# Edited\n")

        live.close(saved)
        live.close(fresh)
        live.close(LiveFixture.url("never-open.md"))
        #expect(live.session.documents.isEmpty == true)
        #expect(live.workspace.files[FileKey(root: "notes", path: "saved.md")]?.tree.source == "# Disk\n")
        #expect(live.workspace.files[FileKey(root: "notes", path: "fresh.md")] == nil)
        #expect(live.diskVersion(of: saved) == LiveFixture.v1)
        #expect(live.isDirty(saved) == false)
        #expect(live.recoveryJournal(for: saved) == nil)
        #expect(live.saveRequest(for: saved) == nil)
    }

    @Test
    func viewsAreTheSessionsViews() throws {
        var live = LiveFixture.live()
        #expect(throws: EditError.unknownDocument(LiveFixture.url("a.md"))) {
            try live.openView(on: LiveFixture.url("a.md"))
        }
        try live.open(LiveFixture.url("a.md"), text: "x", version: nil)
        let view = try live.openView(on: LiveFixture.url("a.md"))
        _ = try live.perform(.type("y"), in: view)
        #expect(live.session.documents[LiveFixture.url("a.md")]?.text.string == "yx")
        live.closeView(view)
        #expect(live.session.views.isEmpty == true)
    }

    @Test
    func updatesIndexEveryEditedDocumentInOrder() throws {
        var live = LiveWorkspace(roots: [WorkspaceRoot(name: "notes", directory: LiveFixture.notes)])
        let org = LiveFixture.url("b.org")
        let markdown = LiveFixture.url("a.md")
        try live.open(org, text: "* B\n", version: LiveFixture.v1)
        try live.open(markdown, text: "# A\n", version: LiveFixture.v1)
        #expect(live.session.documents[org]?.identity.format == .org)
        // Without an ID, the default generator assigns a UUID.
        #expect(live.workspace.files[FileKey(root: "notes", path: "a.md")]?.document.id?.count == 36)
        for document in [org, markdown] {
            _ = try live.apply([Transaction(document: document, expectedRevision: .initial, replacements: [TextReplacement(range: 0 ..< 0, text: "x")])])
        }
        #expect(live.updateIndex() == [markdown, org])
    }
}
