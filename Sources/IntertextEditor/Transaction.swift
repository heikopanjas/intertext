import Foundation
import IntertextCore
import IntertextText

/// Replacements in one document, checked against the revision they were computed from.
public struct Transaction: Sendable, Equatable {
    /// The URI of the document to change.
    public var document: URL
    /// The revision the replacements were computed against. A transaction for any other
    /// revision is stale and rejected.
    public var expectedRevision: SourceRevision
    /// The replacements, in that revision's coordinates, in any order but not overlapping.
    public var replacements: [TextReplacement]

    public init(document: URL, expectedRevision: SourceRevision, replacements: [TextReplacement]) {
        self.document = document
        self.expectedRevision = expectedRevision
        self.replacements = replacements
    }
}
