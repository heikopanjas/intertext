import Foundation
import IntertextCore
import IntertextText

/// A change a session made to one document, reported so that indexes, analysis, and views
/// can follow it.
public struct DocumentChange: Sendable, Equatable {
    /// The URI of the changed document.
    public let document: URL
    /// The revision the replacements apply to.
    public let previousRevision: SourceRevision
    /// The document's revision after the change.
    public let revision: SourceRevision
    /// The replacements in text order, in the coordinates of `previousRevision`.
    public let replacements: [TextReplacement]

    public init(document: URL, previousRevision: SourceRevision, revision: SourceRevision, replacements: [TextReplacement]) {
        self.document = document
        self.previousRevision = previousRevision
        self.revision = revision
        self.replacements = replacements
    }
}
