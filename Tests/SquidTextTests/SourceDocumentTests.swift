import Foundation
import SquidCore
import Testing

@testable import SquidText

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
