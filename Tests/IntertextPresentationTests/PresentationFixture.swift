import Foundation
import IntertextCore
import IntertextText

@testable import IntertextPresentation

/// Snapshots of small in-memory documents.
enum PresentationFixture {

    static let uri = URL(fileURLWithPath: "/notes/a.md")

    static func document(_ text: String, format: SourceFormat = .markdown, language: String? = nil, revision: Int = 0) -> SourceDocument {
        return SourceDocument(identity: SourceIdentity(uri: Self.uri, format: format, language: language), text: TextSnapshot(text), revision: SourceRevision(revision))
    }

    static func snapshot(
        _ text: String,
        format: SourceFormat = .markdown,
        language: String? = nil,
        revision: Int = 0,
        analyzer: DocumentAnalyzer = DocumentAnalyzer()
    ) -> PresentationSnapshot {
        return analyzer.analyze(Self.document(text, format: format, language: language, revision: revision))
    }
}
