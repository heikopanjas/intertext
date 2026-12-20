import Foundation
import IntertextCore
import Testing

@testable import IntertextText

/// Revisions and atomic replacement in `SourceDocument`.
struct SourceDocumentTests {

    private func document() throws -> SourceDocument {
        let uri = try #require(URL(string: "file:///notes/a.swift"))
        return SourceDocument(identity: SourceIdentity(uri: uri, format: .unknown("code"), language: "swift"), text: TextSnapshot("let a = 1\n"))
    }

    @Test
    func editsAdvanceTheRevision() throws {
        var document = try self.document()
        let before = document.text
        try document.replace(4 ..< 5, with: "b")
        #expect(document.text.string == "let b = 1\n")
        #expect(document.revision == SourceRevision(1))
        #expect(before.string == "let a = 1\n")
        #expect(document.identity.language == "swift")
    }

    @Test
    func rejectedEditsChangeNothing() throws {
        var document = try self.document()
        #expect(throws: TextEditError.invalidRange(4 ..< 20)) {
            try document.replace(4 ..< 20, with: "b")
        }
        #expect(document.revision == .initial)
        #expect(document.text.string == "let a = 1\n")
    }
}

extension SourceDocumentTests {

    @Test
    func severalReplacementsAdvanceTheRevisionOnce() throws {
        var document = try self.document()
        let change = try document.replace([TextReplacement(range: 8 ..< 9, text: "2"), TextReplacement(range: 4 ..< 5, text: "b")])
        #expect(document.text.string == "let b = 2\n")
        #expect(document.revision == SourceRevision(1))
        #expect(change.inverse == [TextReplacement(range: 4 ..< 5, text: "a"), TextReplacement(range: 8 ..< 9, text: "1")])
    }

    @Test
    func noReplacementsKeepTheRevision() throws {
        var document = try self.document()
        let change = try document.replace([])
        #expect(change == TextChange(replacements: [], inverse: []))
        #expect(document.revision == .initial)
    }

    @Test
    func rejectedReplacementsChangeNothing() throws {
        var document = try self.document()
        #expect(throws: TextEditError.overlappingReplacements(0 ..< 3, 2 ..< 4)) {
            try document.replace([TextReplacement(range: 0 ..< 3, text: ""), TextReplacement(range: 2 ..< 4, text: "")])
        }
        #expect(document.revision == .initial)
        #expect(document.text.string == "let a = 1\n")
    }
}
