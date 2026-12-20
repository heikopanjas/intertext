import Foundation
import IntertextCore
import IntertextText
import Testing

@testable import IntertextEditor

/// Documents, views, and change sets.
struct EditingSessionTests {

    private static let a = SessionFixture.uri("a.md")
    private static let b = SessionFixture.uri("b.md")

    private static func transaction(_ uri: URL, _ revision: Int, _ replacements: [(Range<Int>, String)]) -> Transaction {
        return Transaction(document: uri, expectedRevision: SourceRevision(revision), replacements: replacements.map { TextReplacement(range: $0.0, text: $0.1) })
    }

    @Test
    func documentsAndViewsOpenAndClose() throws {
        var (session, view) = try SessionFixture.session([("a.md", "hello"), ("b.md", "")])
        #expect(session.views[view] == EditorView(document: Self.a))
        #expect(view.value == 0)
        #expect(throws: EditError.documentAlreadyOpen(Self.a)) {
            try session.open(SessionFixture.document("a.md", "again"))
        }
        let missing = SessionFixture.uri("missing.md")
        #expect(throws: EditError.unknownDocument(missing)) {
            try session.openView(on: missing)
        }
        let second = try session.openView(on: Self.a)
        #expect(second.value == 1)
        session.closeView(second)
        #expect(throws: EditError.unknownView(second)) {
            try session.perform(.selectAll, in: second)
        }
        session.close(Self.a)
        #expect(session.documents[Self.a] == nil)
        #expect(session.views.isEmpty == true)
        #expect(session.history.canUndo(in: Self.a) == false)
    }

    @Test
    func changeSetsApplyToSeveralDocumentsAtOnce() throws {
        var (session, view) = try SessionFixture.session([("a.md", "see b"), ("b.md", "# B\n")])
        try session.run([.select([Selection.caret(4), Selection(anchor: 5, head: 0)])], in: view)
        let changes = try session.apply([
            Self.transaction(Self.a, 0, [(4 ..< 5, "[[b]]")]),
            Self.transaction(Self.b, 0, [(4 ..< 4, ":ID: x\n")])
        ])
        #expect(session.text("a.md") == "see [[b]]")
        #expect(session.text("b.md") == "# B\n:ID: x\n")
        #expect(changes.map(\.revision) == [SourceRevision(1), SourceRevision(1)])
        #expect(changes[0] == DocumentChange(document: Self.a, previousRevision: .initial, revision: SourceRevision(1), replacements: [TextReplacement(range: 4 ..< 5, text: "[[b]]")]))
        // The view's selection covered the whole text, so it still does.
        #expect(session.selections(view) == [Selection(anchor: 9, head: 0)])
    }

    @Test
    func aStaleRevisionInEitherDocumentRejectsBoth() throws {
        var (session, view) = try SessionFixture.session([("a.md", "a"), ("b.md", "b")])
        try session.run([.type("x")], in: view)
        #expect(throws: EditError.staleRevision(Self.a, expected: .initial, current: SourceRevision(1))) {
            try session.apply([Self.transaction(Self.b, 0, [(0 ..< 0, "1")]), Self.transaction(Self.a, 0, [(0 ..< 0, "2")])])
        }
        #expect(session.text("b.md") == "b")
        #expect(session.revision("b.md") == .initial)
    }

    @Test
    func invalidChangeSetsChangeNothing() throws {
        var (session, _) = try SessionFixture.session([("a.md", "é"), ("b.md", "b")])
        #expect(throws: EditError.invalidEdit(Self.a, .invalidRange(1 ..< 2))) {
            try session.apply([Self.transaction(Self.b, 0, [(0 ..< 1, "B")]), Self.transaction(Self.a, 0, [(1 ..< 2, "x")])])
        }
        #expect(throws: EditError.duplicateTransaction(Self.b)) {
            try session.apply([Self.transaction(Self.b, 0, []), Self.transaction(Self.b, 0, [])])
        }
        let missing = SessionFixture.uri("missing.md")
        #expect(throws: EditError.unknownDocument(missing)) {
            try session.apply([Self.transaction(Self.b, 0, [(0 ..< 1, "B")]), Self.transaction(missing, 0, [(0 ..< 0, "x")])])
        }
        #expect(session.text("b.md") == "b")
        #expect(session.history.actionCount == 0)
    }

    @Test
    func emptyTransactionsChangeNothing() throws {
        var (session, _) = try SessionFixture.session([("a.md", "a")])
        #expect(try session.apply([Self.transaction(Self.a, 0, [])]).isEmpty == true)
        #expect(try session.apply([]).isEmpty == true)
        #expect(session.revision("a.md") == .initial)
        #expect(session.history.actionCount == 0)
    }

    @Test
    func aChangeSetUndoesAndRedoesAsOneInEveryDocument() throws {
        var (session, view) = try SessionFixture.session([("a.md", "a"), ("b.md", "b")])
        let viewB = try session.openView(on: Self.b)
        _ = try session.apply([Self.transaction(Self.a, 0, [(1 ..< 1, "1")]), Self.transaction(Self.b, 0, [(1 ..< 1, "2")])])
        let undone = try session.perform(.undo, in: viewB)
        #expect(undone.map(\.document) == [Self.b, Self.a])
        #expect(session.text("a.md") == "a")
        #expect(session.text("b.md") == "b")
        #expect(session.revision("a.md") == SourceRevision(2))
        #expect(session.history.canRedo(in: Self.a) == true)
        _ = try session.perform(.redo, in: view)
        #expect(session.text("a.md") == "a1")
        #expect(session.text("b.md") == "b2")
        #expect(session.selections(view) == [Selection.caret(0)])
    }

    @Test
    func laterChangesInAnotherDocumentBlockUndoAndRedo() throws {
        var (session, view) = try SessionFixture.session([("a.md", "a"), ("b.md", "b")])
        let viewB = try session.openView(on: Self.b)
        _ = try session.apply([Self.transaction(Self.a, 0, [(1 ..< 1, "1")]), Self.transaction(Self.b, 0, [(1 ..< 1, "2")])])
        try session.run([.type("x")], in: viewB)
        #expect(throws: EditError.undoBlocked(Self.b)) {
            try session.perform(.undo, in: view)
        }
        try session.run([.undo], in: viewB)
        try session.run([.undo], in: view)
        #expect(session.text("a.md") == "a")
        #expect(session.text("b.md") == "b")
        // New typing in b drops b's redo stack, and with it the change set from a's.
        try session.run([.type("y")], in: viewB)
        #expect(session.history.canRedo(in: Self.a) == false)
    }

    @Test
    func redoIsBlockedWhileAnotherDocumentHasALaterUndo() throws {
        var (session, view) = try SessionFixture.session([("a.md", "a"), ("b.md", "b")])
        let viewB = try session.openView(on: Self.b)
        try session.run([.type("x")], in: viewB)
        _ = try session.apply([Self.transaction(Self.a, 0, [(1 ..< 1, "1")]), Self.transaction(Self.b, 1, [(0 ..< 0, "2")])])
        try session.run([.undo], in: view)
        try session.run([.undo], in: viewB)
        #expect(session.text("b.md") == "b")
        #expect(throws: EditError.undoBlocked(Self.b)) {
            try session.perform(.redo, in: view)
        }
    }

    @Test
    func closingADocumentDropsChangeSetsThatTouchedIt() throws {
        var (session, view) = try SessionFixture.session([("a.md", "a"), ("b.md", "b")])
        _ = try session.apply([Self.transaction(Self.a, 0, [(1 ..< 1, "1")]), Self.transaction(Self.b, 0, [(1 ..< 1, "2")])])
        try session.run([.type("!")], in: view)
        session.close(Self.b)
        #expect(session.history.actionCount == 1)
        try session.run([.undo, .undo], in: view)
        #expect(session.text("a.md") == "a1")
    }

    @Test
    func otherViewsKeepTheirSelectionsAcrossEdits() throws {
        var (session, view) = try SessionFixture.session([("a.md", "hello world")])
        let other = try session.openView(on: Self.a)
        try session.run([.select([Selection(anchor: 6, head: 11)])], in: other)
        try session.run([.type("Oh, ")], in: view)
        #expect(session.selections(other) == [Selection(anchor: 10, head: 15)])
        #expect(session.selections(view) == [Selection.caret(4)])
        try session.run([.select([Selection(anchor: 10, head: 15)]), .deleteBackward], in: view)
        #expect(session.selections(other) == [Selection.caret(10)])
    }
}
