import Foundation
import IntertextCore
import IntertextText

/// What the host writes to save a document: its text at one revision.
///
/// The host writes `text` atomically, ideally only while the file on disk is still at
/// `expectedVersion`, then reports the new version with `LiveWorkspace.didSave(_:version:)`.
/// Edits made while the write runs stay unsaved.
public struct SaveRequest: Sendable {
    public let document: URL
    public let text: TextSnapshot
    public let revision: SourceRevision
    /// The disk version the document was loaded or last saved at; `nil` when the file has no
    /// copy on disk.
    public let expectedVersion: DiskVersion?

    public init(document: URL, text: TextSnapshot, revision: SourceRevision, expectedVersion: DiskVersion?) {
        self.document = document
        self.text = text
        self.revision = revision
        self.expectedVersion = expectedVersion
    }
}
