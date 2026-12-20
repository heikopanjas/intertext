import Foundation
import IntertextCore
import IntertextText
import Testing

@testable import IntertextEditor

/// Commands, undo grouping, composition, and replay.
struct EditCommandTests {

    private static let a = SessionFixture.uri("a.md")

    @Test
    func typingUndoesAsOneAction() throws {
        var (session, view) = try SessionFixture.session([("a.md", "")])
        try session.run([.type("h"), .type("i")], in: view)
        #expect(session.text("a.md") == "hi")
        #expect(session.history.actionCount == 1)
        try session.run([.undo], in: view)
        #expect(session.text("a.md") == "")
        #expect(session.selections(view) == [Selection.caret(0)])
        try session.run([.redo], in: view)
        #expect(session.text("a.md") == "hi")
        #expect(session.selections(view) == [Selection.caret(2)])
    }

    @Test
    func boundariesSplitTypingGroups() throws {
        var (session, view) = try SessionFixture.session([("a.md", "")])
        try session.run(
            [.type("a"), .endUndoGroup, .type("b"), .move(.documentEnd, extending: false), .type("c"), .deleteBackward, .deleteBackward, .type("d"), .insert("pasted"), .type("e")],
            in: view)
        #expect(session.text("a.md") == "adpastede")
        #expect(session.history.actionCount == 7)
        try session.run([.undo, .undo, .undo, .undo], in: view)
        #expect(session.text("a.md") == "abc")
        try session.run([.undo], in: view)
        #expect(session.text("a.md") == "ab")
    }

    @Test
    func newActionsClearRedo() throws {
        var (session, view) = try SessionFixture.session([("a.md", "")])
        try session.run([.type("a"), .undo], in: view)
        #expect(session.history.canRedo(in: Self.a) == true)
        try session.run([.type("b")], in: view)
        #expect(session.history.canRedo(in: Self.a) == false)
        #expect(try session.perform(.redo, in: view).isEmpty == true)
        try session.run([.undo, .undo], in: view)
        #expect(try session.perform(.undo, in: view).isEmpty == true)
    }

    @Test
    func lineBreaksUseTheDocumentsTerminator() throws {
        var (session, view) = try SessionFixture.session([("a.md", "a\r\nb")])
        try session.run([.move(.documentEnd, extending: false), .insertLineBreak, .type("c")], in: view)
        #expect(session.text("a.md") == "a\r\nb\r\nc")
    }

    @Test
    func deletionRemovesCharactersOrSelections() throws {
        var (session, view) = try SessionFixture.session([("a.md", "ae\u{301}b\r\nc")])
        try session.run([.select([Selection.caret(4)]), .deleteBackward], in: view)
        #expect(session.text("a.md") == "ab\r\nc")
        try session.run([.deleteForward], in: view)
        #expect(session.text("a.md") == "a\r\nc")
        try session.run([.deleteForward], in: view)
        #expect(session.text("a.md") == "ac")
        try session.run([.selectAll, .deleteForward, .deleteBackward, .deleteForward], in: view)
        #expect(session.text("a.md") == "")
        #expect(session.history.actionCount == 2)
    }

    @Test
    func deletionsAtTheEdgesChangeNothing() throws {
        var (session, view) = try SessionFixture.session([("a.md", "ab")])
        #expect(try session.perform(.deleteBackward, in: view).isEmpty == true)
        try session.run([.move(.documentEnd, extending: false)], in: view)
        #expect(try session.perform(.deleteForward, in: view).isEmpty == true)
        #expect(session.history.actionCount == 0)
    }

    @Test
    func everyCaretTypesAndDeletes() throws {
        var (session, view) = try SessionFixture.session([("a.md", "a\nb\nc")])
        try session.run([.select([Selection.caret(5), Selection.caret(1), Selection.caret(3)]), .type("!")], in: view)
        #expect(session.text("a.md") == "a!\nb!\nc!")
        #expect(session.selections(view) == [Selection.caret(2), Selection.caret(5), Selection.caret(8)])
        try session.run([.deleteBackward, .deleteBackward], in: view)
        #expect(session.text("a.md") == "\n\n")
        #expect(session.selections(view) == [Selection.caret(0), Selection.caret(1), Selection.caret(2)])
        try session.run([.undo], in: view)
        #expect(session.text("a.md") == "a!\nb!\nc!")
    }

    @Test
    func selectionsMustSitOnCharacterBoundaries() throws {
        var (session, view) = try SessionFixture.session([("a.md", "e\u{301}\r\n")])
        #expect(throws: EditError.noSelection) {
            try session.perform(.select([]), in: view)
        }
        #expect(throws: EditError.invalidSelection(Selection(anchor: 0, head: 1))) {
            try session.perform(.select([Selection(anchor: 0, head: 1)]), in: view)
        }
        #expect(throws: EditError.invalidSelection(Selection.caret(4))) {
            try session.perform(.select([Selection.caret(4)]), in: view)
        }
        #expect(throws: EditError.invalidSelection(Selection(anchor: 9, head: 0))) {
            try session.perform(.select([Selection(anchor: 9, head: 0)]), in: view)
        }
    }

    @Test
    func touchingAndOverlappingSelectionsMerge() throws {
        var (session, view) = try SessionFixture.session([("a.md", "abcdef")])
        try session.run([.select([Selection(anchor: 4, head: 2), Selection(anchor: 3, head: 5), Selection.caret(5), Selection.caret(0), Selection.caret(0)])], in: view)
        #expect(session.selections(view) == [Selection.caret(0), Selection(anchor: 5, head: 2)])
        try session.run([.select([Selection(anchor: 0, head: 2), Selection(anchor: 2, head: 4)])], in: view)
        #expect(session.selections(view) == [Selection(anchor: 0, head: 2), Selection(anchor: 2, head: 4)])
    }

    @Test
    func movementsFollowCharactersLinesAndTheDocument() throws {
        var (session, view) = try SessionFixture.session([("a.md", "ab\r\ne\u{301}f")])
        let steps: [(EditCommand, [Selection])] = [
            (.move(.characterForward, extending: false), [Selection.caret(1)]),
            (.move(.characterForward, extending: true), [Selection(anchor: 1, head: 2)]),
            (.move(.characterForward, extending: true), [Selection(anchor: 1, head: 4)]),
            (.move(.characterBackward, extending: false), [Selection.caret(1)]),
            (.move(.lineEnd, extending: true), [Selection(anchor: 1, head: 2)]),
            (.move(.characterForward, extending: false), [Selection.caret(2)]),
            (.move(.documentEnd, extending: false), [Selection.caret(8)]),
            (.move(.characterForward, extending: false), [Selection.caret(8)]),
            (.move(.characterBackward, extending: false), [Selection.caret(7)]),
            (.move(.characterBackward, extending: false), [Selection.caret(4)]),
            (.move(.lineEnd, extending: false), [Selection.caret(8)]),
            (.move(.lineStart, extending: true), [Selection(anchor: 8, head: 4)]),
            (.move(.documentStart, extending: true), [Selection(anchor: 8, head: 0)]),
            (.move(.characterBackward, extending: true), [Selection(anchor: 8, head: 0)]),
            (.move(.lineStart, extending: false), [Selection.caret(0)])
        ]
        for (command, expected) in steps {
            try session.run([command], in: view)
            #expect(session.selections(view) == expected, "\(command)")
        }
    }

    @Test
    func movementsCloseTypingGroups() throws {
        var (session, view) = try SessionFixture.session([("a.md", "")])
        try session.run([.type("a"), .move(.characterBackward, extending: false), .type("b")], in: view)
        #expect(session.text("a.md") == "ba")
        #expect(session.history.actionCount == 2)
    }

    @Test
    func overlappingDeletionsFromCaretsInsideAClusterMerge() throws {
        var (session, view) = try SessionFixture.session([("a.md", "ex")])
        let other = try session.openView(on: Self.a)
        try session.run([.select([Selection.caret(1), Selection.caret(2)])], in: other)
        // Replacing "x" with a combining mark leaves the other view's first caret inside the
        // new cluster, so both carets delete it.
        try session.run([.select([Selection(anchor: 1, head: 2)]), .type("\u{301}")], in: view)
        #expect(session.selections(other) == [Selection.caret(1), Selection.caret(3)])
        try session.run([.deleteBackward], in: other)
        #expect(session.text("a.md") == "")
        #expect(session.selections(other) == [Selection.caret(0)])
    }

    @Test
    func compositionUndoesAsOneAction() throws {
        var (session, view) = try SessionFixture.session([("a.md", "ab")])
        try session.run([.move(.characterForward, extending: false), .type("x"), .setComposition("n"), .setComposition("ni")], in: view)
        #expect(session.text("a.md") == "axnib")
        #expect(session.views[view]?.markedRanges == [2 ..< 4])
        try session.run([.setComposition("日本"), .commitComposition], in: view)
        #expect(session.text("a.md") == "ax日本b")
        #expect(session.views[view]?.markedRanges == [])
        #expect(session.selections(view) == [Selection.caret(8)])
        try session.run([.undo], in: view)
        #expect(session.text("a.md") == "axb")
        try session.run([.undo], in: view)
        #expect(session.text("a.md") == "ab")
    }

    @Test
    func cancelingACompositionRestoresTheText() throws {
        var (session, view) = try SessionFixture.session([("a.md", "ab")])
        try session.run([.selectAll, .setComposition("k"), .setComposition("ka")], in: view)
        let changes = try session.perform(.cancelComposition, in: view)
        #expect(changes.count == 2)
        #expect(session.text("a.md") == "ab")
        #expect(session.selections(view) == [Selection(anchor: 0, head: 2)])
        #expect(session.views[view]?.markedRanges == [])
        #expect(session.history.actionCount == 0)
        #expect(try session.perform(.cancelComposition, in: view).isEmpty == true)
    }

    @Test
    func emptyCompositionsLeaveNoHistory() throws {
        var (session, view) = try SessionFixture.session([("a.md", "ab")])
        try session.run([.setComposition("")], in: view)
        #expect(session.views[view]?.markedRanges == [0 ..< 0])
        #expect(try session.perform(.cancelComposition, in: view).isEmpty == true)
        #expect(session.history.actionCount == 0)
    }

    @Test
    func otherCommandsCommitTheComposition() throws {
        var (session, view) = try SessionFixture.session([("a.md", "")])
        let other = try session.openView(on: Self.a)
        try session.run([.setComposition("a")], in: view)
        try session.run([.setComposition("b")], in: other)
        #expect(session.text("a.md") == "ba")
        #expect(session.views[view]?.markedRanges == [])
        try session.run([.type("c")], in: other)
        #expect(session.views[other]?.markedRanges == [])
        try session.run([.setComposition("d")], in: view)
        session.closeView(view)
        #expect(session.text("a.md") == "bcad")
        // Undo follows the document, so the other view undoes the closed view's composition.
        try session.run([.undo], in: other)
        #expect(session.text("a.md") == "bca")
    }

    @Test
    func historyKeepsWithinItsLimits() throws {
        var (session, view) = try SessionFixture.session([("a.md", "")], limit: HistoryLimit(actions: 2, bytes: 10))
        try session.run([.insert("a"), .insert("b"), .insert("c")], in: view)
        #expect(session.history.actionCount == 2)
        try session.run([.undo, .undo], in: view)
        #expect(session.text("a.md") == "a")
        #expect(session.history.canUndo(in: Self.a) == false)
        try session.run([.insert("0123456789")], in: view)
        #expect(session.history.actionCount == 1)
        #expect(session.history.retainedBytes == 10)
        try session.run([.type("x"), .type("y")], in: view)
        #expect(session.history.actionCount == 1)
        #expect(session.history.limit == HistoryLimit(actions: 2, bytes: 10))
    }

    @Test
    func replayingCommandsGivesTheSameTextAndHistory() throws {
        let commands: [EditCommand] = [
            .type("Hello"), .insertLineBreak, .type("wrld"), .move(.characterBackward, extending: false), .move(.characterBackward, extending: false),
            .move(.characterBackward, extending: false), .type("o"), .selectAll, .setComposition("x"), .commitComposition, .undo, .move(.lineStart, extending: true),
            .deleteForward, .undo, .redo, .endUndoGroup, .type("!")
        ]
        var (first, firstView) = try SessionFixture.session([("a.md", "")])
        var (second, secondView) = try SessionFixture.session([("a.md", "")])
        try first.run(commands, in: firstView)
        try second.run(commands, in: secondView)
        #expect(first.text("a.md") == second.text("a.md"))
        #expect(first.history == second.history)
        #expect(first.views == second.views)
        #expect(first.text("a.md") == "!world")
    }
}
