import IntertextCore
import IntertextText

/// One change in a recovery journal: replacements in the coordinates of the text before it.
public struct RecoveryEntry: Sendable, Equatable, Codable {
    /// The document's revision after the change.
    public var revision: SourceRevision
    public var replacements: [TextReplacement]

    public init(revision: SourceRevision, replacements: [TextReplacement]) {
        self.revision = revision
        self.replacements = replacements
    }
}
