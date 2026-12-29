import Foundation
import IntertextCore
import IntertextText
import Testing

@testable import IntertextEditor

/// Undo and redo around actions that several documents share. What history offers must always start from the text that is there.
struct SharedHistoryTests {

    /// SplitMix64, so a failing seed can be run again.
    private struct SeededGenerator: RandomNumberGenerator {
        var seed: UInt64

        mutating func next() -> UInt64 {
            self.seed &+= 0x9E37_79B9_7F4A_7C15
            var value = self.seed
            value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
            value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
            return value ^ (value >> 31)
        }
    }

    private static func uri(_ name: String) -> URL {
        return SessionFixture.uri(name)
    }

    /// Inserts `text` at the start of each document as one action.
    private static func insert(_ text: String, into names: [String], of session: inout EditingSession) throws -> Void {
        let transactions = try names.map { name in
            return Transaction(document: Self.uri(name), expectedRevision: try #require(session.revision(name)), replacements: [TextReplacement(range: 0 ..< 0, text: text)])
        }
        _ = try session.apply(transactions)
    }

    private static func undo(in name: String, of session: inout EditingSession) throws -> [DocumentChange] {
        return try session.perform(.undo, in: try session.openView(on: Self.uri(name)))
    }

    private static func redo(in name: String, of session: inout EditingSession) throws -> [DocumentChange] {
        return try session.perform(.redo, in: try session.openView(on: Self.uri(name)))
    }

    @Test
    func closingAPeerNeverUndoesTheWrongCharacter() throws {
        var (session, _) = try SessionFixture.session([("a", ""), ("b", "")])
        try Self.insert("A", into: ["a"], of: &session)
        try Self.insert("X", into: ["a", "b"], of: &session)
        session.close(Self.uri("b"))
        // The inverse of the first insertion deletes at 0, where the shared X is now.
        #expect(try Self.undo(in: "a", of: &session).isEmpty == true)
        #expect(session.text("a") == "XA")
        #expect(session.history.actionCount == 0)
        #expect(session.history.retainedBytes == 0)
    }

    @Test
    func actionsAfterALostOneCanStillBeUndone() throws {
        var (session, _) = try SessionFixture.session([("a", ""), ("b", "")])
        try Self.insert("1", into: ["a"], of: &session)
        try Self.insert("2", into: ["a", "b"], of: &session)
        try Self.insert("3", into: ["a"], of: &session)
        session.close(Self.uri("b"))
        #expect(session.history.actionCount == 1)
        _ = try Self.undo(in: "a", of: &session)
        #expect(session.text("a") == "21")
        #expect(session.history.canUndo(in: Self.uri("a")) == false)
        _ = try Self.redo(in: "a", of: &session)
        #expect(session.text("a") == "321")
    }

    @Test
    func aLossSpreadsAlongAChainOfDocuments() throws {
        var (session, _) = try SessionFixture.session([("a", ""), ("b", ""), ("c", ""), ("d", "")])
        try Self.insert("c", into: ["c"], of: &session)
        try Self.insert("d", into: ["d"], of: &session)
        try Self.insert("2", into: ["b", "c"], of: &session)
        try Self.insert("3", into: ["a", "b"], of: &session)
        try Self.insert("4", into: ["c"], of: &session)
        session.close(Self.uri("a"))
        #expect(session.history.canUndo(in: Self.uri("b")) == false)
        // The one action in c that is newer than what it shares with b stays.
        _ = try Self.undo(in: "c", of: &session)
        #expect(session.text("c") == "2c")
        #expect(session.history.canUndo(in: Self.uri("c")) == false)
        _ = try Self.undo(in: "d", of: &session)
        #expect(session.text("d")?.isEmpty == true)
    }

    @Test
    func anotherEditAfterUndoDropsTheRedoThatNeededIt() throws {
        var (session, _) = try SessionFixture.session([("a", ""), ("b", "")])
        try Self.insert("1", into: ["b"], of: &session)
        try Self.insert("X", into: ["a", "b"], of: &session)
        try Self.insert("B", into: ["b"], of: &session)
        _ = try Self.undo(in: "b", of: &session)
        _ = try Self.undo(in: "b", of: &session)
        #expect(session.text("b") == "1")
        try Self.insert("other", into: ["a"], of: &session)
        #expect(session.history.canRedo(in: Self.uri("b")) == false)
        // What was before the shared action is still undone.
        _ = try Self.undo(in: "b", of: &session)
        #expect(session.text("b")?.isEmpty == true)
        #expect(session.text("a") == "other")
    }

    @Test
    func droppingTheOldestActionDropsTheRedoThatNeededIt() throws {
        var (session, _) = try SessionFixture.session([("a", ""), ("b", "")], limit: HistoryLimit(actions: 2))
        try Self.insert("1", into: ["a"], of: &session)
        try Self.insert("2", into: ["a"], of: &session)
        _ = try Self.undo(in: "a", of: &session)
        _ = try Self.undo(in: "a", of: &session)
        try Self.insert("b", into: ["b"], of: &session)
        #expect(session.history.canRedo(in: Self.uri("a")) == false)
        #expect(session.history.actionCount == 1)
        #expect(session.history.retainedBytes == 1)
        #expect(session.history.canUndo(in: Self.uri("b")) == true)
    }

    /// The text of each document an action changed, before and after it.
    private typealias Texts = [String: (before: String, after: String)]

    /// Checks that each step in a document's history starts from the text the one before it leaves, with the document's text between
    /// what can be undone and what can be redone.
    private static func verify(_ session: EditingSession, _ names: [String], _ texts: [Int: Texts]) throws -> Void {
        for name in names {
            var current = try #require(session.text(name))
            for id in try #require(session.history.undoStacks[Self.uri(name)]).reversed() {
                let step = try #require(texts[id]?[name])
                try #require(step.after == current)
                current = step.before
            }
            current = try #require(session.text(name))
            for id in try #require(session.history.redoStacks[Self.uri(name)]).reversed() {
                let step = try #require(texts[id]?[name])
                try #require(step.before == current)
                current = step.after
            }
        }
        let history = session.history
        try #require(history.retainedBytes == history.actions.values.reduce(0) { $0 + $1.cost })
        try #require(Set(history.order) == Set(history.actions.keys))
        try #require(Set(history.undoStacks.values.joined()).union(history.redoStacks.values.joined()) == Set(history.order))
    }

    @Test(arguments: UInt64(0) ..< 40)
    func historyAlwaysFitsTheTextAfterRandomEdits(seed: UInt64) throws {
        var random = SeededGenerator(seed: seed)
        let names = ["a", "b", "c", "d"]
        var (session, _) = try SessionFixture.session(names.map { ($0, "") }, limit: HistoryLimit(actions: seed.isMultiple(of: 2) == true ? 6 : 1000))
        var texts: [Int: Texts] = [:]
        for step in 0 ..< 150 {
            let name = try #require(names.randomElement(using: &random))
            switch Int.random(in: 0 ..< 10, using: &random) {
                case 0 ..< 5:
                    let changed = Array(names.shuffled(using: &random).prefix(Int.random(in: 1 ... 3, using: &random)))
                    let before = changed.map { session.text($0) ?? "" }
                    try Self.insert("\(step),", into: changed, of: &session)
                    let id = try #require(session.history.order.last)
                    texts[id] = Dictionary(uniqueKeysWithValues: zip(changed, before).map { ($0, (before: $1, after: "\(step),\($1)")) })
                case 5 ..< 7:
                    // Blocked while a peer has something newer, which changes nothing.
                    _ = try? Self.undo(in: name, of: &session)
                case 7 ..< 9:
                    _ = try? Self.redo(in: name, of: &session)
                default:
                    let text = try #require(session.text(name))
                    session.close(Self.uri(name))
                    try session.open(SessionFixture.document(name, text))
            }
            try Self.verify(session, names, texts)
        }
    }
}
