import Foundation
import IntertextCore
import IntertextText

/// What the host writes to save a document: its text at one revision.
///
/// The host writes `text` atomically, ideally only while the file on disk is still at
/// `expectedVersion`, then reports the new version with `LiveWorkspace.didSave(_:version:)`.
/// Edits made while the write runs stay unsaved. Requests come from
/// `LiveWorkspace.saveRequest(for:)`, and each counts once.
public struct SaveRequest: Sendable {
    public let document: URL
    public let text: TextSnapshot
    public let revision: SourceRevision
    /// The disk version the document was loaded or last saved at; `nil` when the file has no
    /// copy on disk.
    public let expectedVersion: DiskVersion?
    /// The state of the file on disk the request was made for; see `OpenFile.generation`.
    let generation: Int
}
