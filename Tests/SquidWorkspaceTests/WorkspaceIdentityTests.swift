import Foundation
import SquidCore
import SquidIndex
import Testing

@testable import SquidWorkspace

/// Provisional document IDs and the edits that write them into files.
struct WorkspaceIdentityTests {

    private func key(_ path: String) -> FileKey {
        return FileKey(root: "notes", path: path)
    }

    /// A workspace whose generated IDs are `new-1`, `new-2`, … in order.
    private func workspace() -> Workspace {
        let counter = Counter()
        return Workspace(makeID: { return "new-\(counter.next())" })
    }

    /// Applies the pending insertion for `file` to `source`.
    private func inserted(_ workspace: Workspace, _ file: FileKey, _ source: String) throws -> String {
        let edit = try #require(workspace.idInsertions.first { $0.file == file })
        return try #require(edit.edit.applied(to: source))
    }

    @Test(arguments: [
        ("a.org", "* Heading\n", ":PROPERTIES:\n:ID: new-1\n:END:\n* Heading\n"),
        ("a.org", ":PROPERTIES:\n:ROAM_ALIASES: x\n:END:\n", ":PROPERTIES:\n:ID: new-1\n:ROAM_ALIASES: x\n:END:\n"),
        ("a.org", "\r\n:properties:\r\n:end:\r\n", "\r\n:properties:\r\n:ID: new-1\r\n:end:\r\n"),
        ("a.org", "* H\r\n", ":PROPERTIES:\r\n:ID: new-1\r\n:END:\r\n* H\r\n"),
        ("a.md", "# Title\n", "---\nid: new-1\n---\n# Title\n"),
        ("a.md", "---\ntitle: x\n---\n", "---\nid: new-1\ntitle: x\n---\n"),
        ("a.md", "---\r---\r", "---\rid: new-1\r---\r"),
        ("a.md", "# T\r", "---\rid: new-1\r---\r# T\r"),
        ("a.markdown", "", "---\nid: new-1\n---\n")
    ])
    func insertionWritesTheProvisionalID(path: String, source: String, expected: String) throws {
        var workspace = self.workspace()
        let file = self.key(path)
        try workspace.update(file: file, source: source)
        #expect(workspace.files[file]?.document.id == "new-1")
        #expect(workspace.index.summary(of: file)?.id == DocumentID(rawValue: "new-1"))
        let edited = try self.inserted(workspace, file, source)
        #expect(edited == expected)

        try workspace.update(file: file, source: edited)
        #expect(workspace.idInsertions.isEmpty == true)
        #expect(workspace.files[file]?.document.id == "new-1")
    }

    @Test
    func insertionsAreSortedByFile() throws {
        var workspace = self.workspace()
        try workspace.update(file: self.key("z.md"), source: "")
        try workspace.update(file: self.key("a.md"), source: "")
        try workspace.update(file: self.key("m.md"), source: "---\nid: m\n---\n")
        #expect(workspace.idInsertions.map(\.file) == [self.key("a.md"), self.key("z.md")])
    }

    @Test
    func removingAnIDCarrierGetsAFreshProvisionalID() throws {
        var workspace = self.workspace()
        let file = self.key("a.md")
        try workspace.update(file: file, source: "---\nid: kept\n---\n")
        try workspace.update(file: file, source: "# No ID now\n")
        #expect(workspace.files[file]?.document.id == "new-1")
    }

    @Test
    func provisionalIDStaysStableAcrossUpdates() throws {
        var workspace = self.workspace()
        let file = self.key("a.md")
        try workspace.update(file: file, source: "# One\n")
        try workspace.update(file: file, source: "# Two\n")
        #expect(workspace.files[file]?.document.id == "new-1")
        #expect(workspace.idInsertions.count == 1)
    }

    @Test(arguments: [("a.org", ":PROPERTIES:\n:ID: bad]id\n:END:\n"), ("a.md", "---\nid: [a, b]\n---\n"), ("b.md", "---\nid: kept\n---\n")])
    func existingCarriersGetNoEdit(path: String, source: String) throws {
        var workspace = self.workspace()
        try workspace.update(file: self.key(path), source: source)
        #expect(workspace.idInsertions.isEmpty == true)
    }

    @Test
    func unsupportedFormatsThrow() {
        var workspace = self.workspace()
        #expect(throws: WorkspaceError.unsupportedFormat(self.key("a.txt"))) {
            try workspace.update(file: self.key("a.txt"), source: "x")
        }
    }

    @Test
    func diagnosticsCombineNormalizationAndIndex() throws {
        var workspace = self.workspace()
        try workspace.update(file: self.key("a.md"), source: "---\nid: same\n---\n")
        try workspace.update(file: self.key("b.org"), source: ":PROPERTIES:\n:ID: same\n:END:\n* H\n:PROPERTIES:\n:ID: x y\n:END:\n")
        #expect(workspace.diagnostics(for: self.key("b.org")).map(\.severity) == [.error, .warning])
        #expect(workspace.diagnostics(for: self.key("missing.md")).isEmpty == true)
    }

    @Test
    func removeDropsTheFile() throws {
        var workspace = self.workspace()
        try workspace.update(file: self.key("a.md"), source: "# A\n")
        workspace.remove(file: self.key("a.md"))
        #expect(workspace.files.isEmpty == true)
        #expect(workspace.index.files.isEmpty == true)
    }

    @Test
    func defaultIDsAreLowercaseUUIDs() throws {
        var workspace = Workspace()
        try workspace.update(file: self.key("a.md"), source: "")
        let id = try #require(workspace.files[self.key("a.md")]?.document.id)
        #expect(id.count == 36)
        #expect(id == id.lowercased())
    }
}

/// A thread-safe counter for deterministic test IDs.
private final class Counter: @unchecked Sendable {
    private var value = 0
    private let lock = NSLock()

    func next() -> Int {
        self.lock.lock()
        defer { self.lock.unlock() }
        self.value += 1
        return self.value
    }
}
