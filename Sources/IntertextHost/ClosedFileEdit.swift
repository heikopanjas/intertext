import Foundation
import IntertextText

/// Edits for a file that isn't open, for the host to apply to the file on disk.
///
/// The edits were computed from the text the workspace indexed at `expectedVersion`. The host
/// applies them only while the file is still at that version, then reports the result with
/// `LiveWorkspace.fileChanged(at:text:version:)`; otherwise they are stale and must be
/// computed again.
public struct ClosedFileEdit: Sendable, Equatable {
    public var file: URL
    /// The disk version the edits were computed from; `nil` when the host never reported one.
    public var expectedVersion: DiskVersion?
    /// The replacements, in that version's UTF-8 coordinates, not overlapping.
    public var replacements: [TextReplacement]

    public init(file: URL, expectedVersion: DiskVersion?, replacements: [TextReplacement]) {
        self.file = file
        self.expectedVersion = expectedVersion
        self.replacements = replacements
    }

    /// `text` with the replacements applied, or `nil` when they don't fit it.
    public func applied(to text: String) -> String? {
        return (try? TextSnapshot(text).replacing(self.replacements))?.string
    }
}
