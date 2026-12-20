import Foundation
import IntertextCore
import IntertextText

@testable import IntertextEditor

/// Builds sessions over small in-memory documents.
enum SessionFixture {

    static func uri(_ name: String) -> URL {
        return URL(fileURLWithPath: "/notes/" + name)
    }

    static func document(_ name: String, _ text: String) -> SourceDocument {
        return SourceDocument(identity: SourceIdentity(uri: Self.uri(name), format: .markdown, language: nil), text: TextSnapshot(text))
    }

    /// A session with one document per entry and one view on the first.
    static func session(_ documents: [(String, String)], limit: HistoryLimit = HistoryLimit()) throws -> (EditingSession, ViewID) {
        var session = EditingSession(historyLimit: limit)
        for (name, text) in documents {
            try session.open(Self.document(name, text))
        }
        let view = try session.openView(on: Self.uri(documents[0].0))
        return (session, view)
    }
}

extension EditingSession {

    func text(_ name: String) -> String? {
        return self.documents[SessionFixture.uri(name)]?.text.string
    }

    func revision(_ name: String) -> SourceRevision? {
        return self.documents[SessionFixture.uri(name)]?.revision
    }

    func selections(_ view: ViewID) -> [Selection] {
        return self.views[view]?.selections ?? []
    }

    /// Performs each command in order, ignoring the reported changes.
    mutating func run(_ commands: [EditCommand], in view: ViewID) throws(EditError) -> Void {
        for command in commands {
            _ = try self.perform(command, in: view)
        }
    }
}
