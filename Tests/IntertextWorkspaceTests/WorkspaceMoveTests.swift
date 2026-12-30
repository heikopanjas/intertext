import Foundation
import IntertextCore
import IntertextIndex
import Testing

@testable import IntertextWorkspace

/// Move plans: path rewrites within a root, `id:` conversions across roots, and what declined
/// edits leave behind.
struct WorkspaceMoveTests {

    private static func key(_ path: String, root: String = "notes") -> FileKey {
        return FileKey(root: root, path: path)
    }

    private static let a = Self.key("a.md")
    private static let b = Self.key("dir/b.md")
    private static let c = Self.key("dir/c.org")
    private static let spaced = Self.key("my file.md")

    private static let sources: [FileKey: String] = [
        Self.a: "---\nid: a-id\n---\n# A\n[b](dir/b.md) [self](a.md#a) [c](dir/c.org) [web](https://example.com) [out](../../x.md) [id](id:c-id)\n",
        Self.b: "[a](../a.md)\n[anchored](../a.md#a)\n[spaced](../my%20file.md)\n",
        Self.c: ":PROPERTIES:\n:ID: c-id\n:END:\n[[file:../a.md::*A]] [[../a.md]] [[id:a-id]]\n",
        Self.spaced: "---\nid: spaced-id\n---\n"
    ]

    /// Files are added in sorted order, so generated IDs are `new-1`, `new-2`, … in a fixed order.
    private func workspace(_ sources: [FileKey: String] = Self.sources) throws -> Workspace {
        let counter = Counter()
        var workspace = Workspace(makeID: { return "new-\(counter.next())" })
        for (file, source) in sources.sorted(by: { $0.key < $1.key }) {
            try workspace.update(file: file, source: source)
        }
        return workspace
    }

    /// Each update's reason and its edits' replacement texts, keyed by the link's source path
    /// and raw destination, such as `dir/b.md ../a.md`.
    private func summary(_ plan: MovePlan) -> [String: (LinkUpdateReason, [String])] {
        var result: [String: (LinkUpdateReason, [String])] = [:]
        for update in plan.updates {
            result["\(update.link.source.path) \(update.link.rawDestination)"] = (update.reason, update.edits.map(\.edit.replacement))
        }
        return result
    }

    /// Applies every edit of `plan`, moves the file's source, and re-indexes everything.
    private func applying(_ plan: MovePlan, to sources: [FileKey: String]) throws -> Workspace {
        var edited = sources
        edited[plan.to] = edited[plan.from]
        edited[plan.from] = nil
        return try self.workspace(try EditFixture.applying(plan.idInsertions + plan.updates.flatMap(\.edits), to: edited))
    }

    /// The helper that applies the plans must notice a plan that doesn't fit, or these tests would prove nothing.
    @Test
    func editsThatDontFitFailTheTest() throws {
        let start = SourceLocation.start
        let far = SourceLocation(utf8Offset: 9_999, line: 99, column: 1)
        let insertion = SourceEdit(range: SourceSpan(start: start, end: start), replacement: "x")
        #expect(try EditFixture.applying([FileEdit(file: Self.a, edit: insertion)], to: [Self.a: "a"]) == [Self.a: "xa"])
        withKnownIssue("a missing file") {
            _ = try EditFixture.applying([FileEdit(file: Self.key("missing.md"), edit: insertion)], to: Self.sources)
        }
        withKnownIssue("a range outside the text") {
            _ = try EditFixture.applying([FileEdit(file: Self.a, edit: SourceEdit(range: SourceSpan(start: far, end: far), replacement: "x"))], to: Self.sources)
        }
    }

    @Test
    func renameInPlaceRewritesIncomingAndSelfLinks() throws {
        let renamed = Self.key("a2.md")
        let plan = try self.workspace().planMove(from: Self.a, to: renamed)
        let summary = self.summary(plan)
        #expect(summary.count == 5)
        #expect(summary["dir/b.md ../a.md"]?.1 == ["../a2.md"])
        #expect(summary["dir/b.md ../a.md#a"]?.1 == ["../a2.md#a"])
        #expect(summary["dir/c.org file:../a.md::*A"]?.1 == ["file:../a2.md::*A"])
        #expect(summary["dir/c.org ../a.md"]?.1 == ["../a2.md"])
        #expect(summary["a.md a.md#a"]?.1 == ["a2.md#a"])
        #expect(plan.updates.allSatisfy { $0.reason == .rewritePath } == true)
        #expect(plan.updates.first?.targetIfSkipped == .unresolved(.notFound))
        #expect(plan.idInsertions.isEmpty == true)

        let after = try self.applying(plan, to: Self.sources)
        #expect(after.index.brokenLinks.compactMap(\.label) == ["out"])
        #expect(after.index.backlinks(to: renamed).map(\.rawDestination).sorted() == ["../a2.md", "../a2.md", "../a2.md#a", "a2.md#a", "file:../a2.md::*A", "id:a-id"])
    }

    @Test
    func orgUntypedPathsKeepALeadingDot() throws {
        let plan = try self.workspace().planMove(from: Self.a, to: Self.key("dir/a.md"))
        let rewrites = plan.updates.filter { $0.link.source == Self.c }.flatMap(\.edits).map(\.edit.replacement)
        #expect(rewrites == ["file:a.md::*A", "./a.md"])
    }

    @Test
    func movingDownADirectoryRewritesOwnRelativeLinks() throws {
        let moved = Self.key("dir/a.md")
        let plan = try self.workspace().planMove(from: Self.a, to: moved)
        let own = plan.updates.filter { $0.link.source == Self.a }
        #expect(own.map(\.link.rawDestination) == ["dir/b.md", "dir/c.org"])
        #expect(own.flatMap(\.edits).map(\.edit.replacement) == ["b.md", "c.org"])
        #expect(own.flatMap(\.edits).allSatisfy { $0.file == moved } == true)
        #expect(try self.applying(plan, to: Self.sources).index.brokenLinks.compactMap(\.label) == ["out"])
    }

    @Test
    func markdownPathsArePercentEncoded() throws {
        let plan = try self.workspace().planMove(from: Self.spaced, to: Self.key("sub/my file 2.md"))
        #expect(plan.updates.flatMap(\.edits).map(\.edit.replacement) == ["../sub/my%20file%202.md"])
    }

    @Test
    func markdownFilePrefixesSurviveARewrite() throws {
        let sources: [FileKey: String] = [Self.key("old.md"): "# Old\n", Self.key("reader.md"): "[o](file:old.md#old)\n"]
        let plan = try self.workspace(sources).planMove(from: Self.key("old.md"), to: Self.key("new.md"))
        #expect(plan.updates.flatMap(\.edits).map(\.edit.replacement) == ["file:new.md#old"])
    }

    @Test
    func declinedRewriteShowsTheFileTheOldSpellingFinds() throws {
        let sources: [FileKey: String] = [
            Self.key("a/notes.md"): "[index](index.md)\n",
            Self.key("a/index.md"): "# A index\n",
            Self.key("b/index.md"): "# B index\n"
        ]
        let plan = try self.workspace(sources).planMove(from: Self.key("a/notes.md"), to: Self.key("b/notes.md"))
        let update = try #require(plan.updates.first)
        #expect(update.edits.map(\.edit.replacement) == ["../a/index.md"])
        #expect(update.targetIfSkipped.file == Self.key("b/index.md"))
    }

    @Test
    func movingAcrossRootsConvertsToIDLinks() throws {
        let moved = Self.key("a.md", root: "other")
        let plan = try self.workspace().planMove(from: Self.a, to: moved)
        let summary = self.summary(plan)
        #expect(summary["dir/b.md ../a.md"]?.0 == .convertToID)
        #expect(summary["dir/b.md ../a.md"]?.1 == ["id:a-id"])
        #expect(summary["dir/c.org ../a.md"]?.1 == ["id:a-id"])
        // Both anchors match heading A, which gets one new ID however many links need it.
        #expect(summary["dir/b.md ../a.md#a"]?.1 == ["id:new-2"])
        #expect(summary["dir/c.org file:../a.md::*A"]?.1 == ["id:new-2"])
        #expect(summary["a.md dir/c.org"]?.1 == ["id:c-id"])
        #expect(summary["a.md dir/b.md"]?.1 == ["id:new-1"])
        #expect(summary["a.md a.md#a"] == nil)
        #expect(plan.idInsertions.map(\.file) == [Self.b, moved])
        #expect(plan.idInsertions.map(\.edit.replacement) == ["---\nid: new-1\n---\n", " <!-- id: new-2 -->"])

        // Every incoming link now uses an ID, plus c's own id: link and the moved self-link.
        let after = try self.applying(plan, to: Self.sources)
        #expect(after.index.backlinks(to: moved).count == 6)
        #expect(after.index.links(from: moved).compactMap(\.target.file) == [Self.b, moved, Self.c, Self.c])
    }

    @Test
    func movingAFileWithAProvisionalIDAcrossRootsInsertsIt() throws {
        let sources: [FileKey: String] = [Self.key("plain.md"): "# Plain\n", Self.key("reader.md"): "[p](plain.md)\n"]
        let moved = Self.key("plain.md", root: "other")
        let plan = try self.workspace(sources).planMove(from: Self.key("plain.md"), to: moved)
        #expect(plan.updates.map(\.reason) == [.convertToID])
        #expect(plan.idInsertions.map(\.file) == [moved])
    }

    @Test
    func conversionsCollectOneInsertionPerTarget() throws {
        let sources: [FileKey: String] = [
            Self.key("hub.md"): "---\nid: hub\n---\n[x](x.md) [y](y.md) [x again](x.md)\n",
            Self.key("x.md"): "# X\n",
            Self.key("y.md"): "# Y\n"
        ]
        let plan = try self.workspace(sources).planMove(from: Self.key("hub.md"), to: Self.key("hub.md", root: "other"))
        #expect(plan.updates.map(\.reason) == [.convertToID, .convertToID, .convertToID])
        #expect(plan.idInsertions.map(\.file) == [Self.key("x.md"), Self.key("y.md")])
    }

    @Test
    func anchorsThatMatchNothingCantFollowAcrossRoots() throws {
        let sources: [FileKey: String] = [Self.key("target.md"): "# T\n", Self.key("reader.md"): "[x](target.md#nope)\n"]
        // A broken anchor isn't a backlink, so only the moved file's own link reaches the plan.
        let plan = try self.workspace(sources).planMove(from: Self.key("reader.md"), to: Self.key("reader.md", root: "other"))
        #expect(plan.updates.map(\.reason) == [.anchorCannotFollow])
        #expect(plan.updates.first?.edits.isEmpty == true)
    }

    @Test
    func noUsableIDMeansNoEdit() throws {
        let sources: [FileKey: String] = [
            Self.key("bad.md"): "---\nid: [x]\n---\n[gone](gone.md)\n",
            Self.key("reader.md"): "[bad](bad.md)\n"
        ]
        let plan = try self.workspace(sources).planMove(from: Self.key("bad.md"), to: Self.key("bad.md", root: "other"))
        #expect(plan.updates.map(\.reason) == [.noUsableID, .noUsableID])
        #expect(plan.updates.allSatisfy { $0.edits.isEmpty == true } == true)
    }

    @Test
    func unknownFilesHaveEmptyPlans() throws {
        let plan = try self.workspace().planMove(from: Self.key("none.md"), to: Self.key("x.md"))
        #expect(plan == MovePlan(from: Self.key("none.md"), to: Self.key("x.md")))
    }
}
