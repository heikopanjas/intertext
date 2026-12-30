import Foundation
import IntertextCore
import IntertextText
import Testing

@testable import IntertextEditor

/// Carets and selections stand only where a character starts or ends, whatever an edit joins or splits.
struct CaretBoundaryTests {

    private static let a = SessionFixture.uri("a.md")

    private static func insert(_ text: String, at offset: Int, into session: inout EditingSession) throws -> Void {
        let revision = try #require(session.revision("a.md"))
        _ = try session.apply([Transaction(document: Self.a, expectedRevision: revision, replacements: [TextReplacement(range: offset ..< offset, text: text)])])
    }

    private static func areValid(_ session: EditingSession) -> Bool {
        guard let text = session.documents[Self.a]?.text else {
            return false
        }
        return session.views.values.flatMap(\.selections).allSatisfy { text.isCharacterBoundary($0.anchor) == true && text.isCharacterBoundary($0.head) == true }
    }

    /// Text that joins the character before it: marks, modifiers, joiners, the second half of a flag, and the line feed of a CRLF.
    @Test(arguments: [("e", "\u{301}"), ("\u{1F44D}", "\u{1F3FD}"), ("\u{1F468}", "\u{200D}\u{1F469}"), ("\u{1F1E9}", "\u{1F1EA}"), ("\r", "\n")])
    func aJoinedCharacterMovesTheCaretOut(base: String, mark: String) throws {
        let length = base.utf8.count
        for (affinity, expected) in [(SelectionAffinity.before, 0), (.after, length + mark.utf8.count)] {
            var (session, view) = try SessionFixture.session([("a.md", base + "z")])
            try session.run([.select([Selection.caret(length, affinity: affinity)])], in: view)
            try Self.insert(mark, at: length, into: &session)
            #expect(session.selections(view) == [Selection.caret(expected, affinity: affinity)])
            // One deletion takes the whole character.
            try session.run([affinity == .before ? .deleteForward : .deleteBackward], in: view)
            #expect(session.text("a.md") == "z")
            try session.run([.undo, .undo], in: view)
            #expect(session.text("a.md") == base + "z")
            #expect(Self.areValid(session) == true)
            try session.run([.redo, .redo], in: view)
            #expect(session.text("a.md") == "z")
            #expect(Self.areValid(session) == true)
        }
    }

    /// A selection takes in the characters its ends are inside of, whichever way it was made.
    @Test(arguments: [true, false])
    func aSelectionGrowsToWholeCharacters(isReversed: Bool) throws {
        var (session, view) = try SessionFixture.session([("a.md", "abcd")])
        try session.run([.select([Selection(anchor: isReversed == true ? 3 : 1, head: isReversed == true ? 1 : 3)])], in: view)
        try Self.insert("\u{301}", at: 3, into: &session)
        #expect(session.selections(view) == [Selection(anchor: isReversed == true ? 5 : 1, head: isReversed == true ? 1 : 5)])
        try Self.insert("\u{301}", at: 1, into: &session)
        #expect(session.selections(view) == [Selection(anchor: isReversed == true ? 7 : 3, head: isReversed == true ? 3 : 7)])
    }

    /// A letter typed before a combining mark becomes one character with it, and the caret goes behind that.
    @Test
    func typingBeforeAMarkEndsBehindIt() throws {
        var (session, view) = try SessionFixture.session([("a.md", "\u{301}b")])
        try session.run([.type("e")], in: view)
        #expect(session.text("a.md") == "e\u{301}b")
        #expect(session.selections(view) == [Selection.caret(3)])
        try session.run([.deleteBackward], in: view)
        #expect(session.text("a.md") == "b")
    }

    /// Two carets that a deletion makes one stay one after undo and redo, and type once.
    @Test
    func redoBringsBackOneCaret() throws {
        var (session, view) = try SessionFixture.session([("a.md", "test")])
        try session.run([.select([Selection.caret(1), Selection.caret(2)]), .deleteBackward], in: view)
        #expect(session.selections(view) == [Selection.caret(0)])
        for _ in 0 ..< 2 {
            try session.run([.undo], in: view)
            #expect(session.selections(view) == [Selection.caret(1), Selection.caret(2)])
            try session.run([.redo], in: view)
            #expect(session.selections(view) == [Selection.caret(0)])
        }
        try session.run([.type("x")], in: view)
        #expect(session.text("a.md") == "xst")
    }

    @Test
    func reversedAndTouchingSelectionsRedoAsTheyWere() throws {
        var (session, view) = try SessionFixture.session([("a.md", "abcdef")])
        try session.run([.select([Selection(anchor: 2, head: 0), Selection(anchor: 4, head: 2)]), .deleteBackward], in: view)
        #expect(session.text("a.md") == "ef")
        #expect(session.selections(view) == [Selection.caret(0)])
        try session.run([.undo], in: view)
        #expect(session.selections(view) == [Selection(anchor: 2, head: 0), Selection(anchor: 4, head: 2)])
        try session.run([.redo, .type("x")], in: view)
        #expect(session.text("a.md") == "xef")
    }
}
