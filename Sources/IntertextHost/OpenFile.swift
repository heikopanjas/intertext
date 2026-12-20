import IntertextCore
import IntertextIndex
import IntertextWorkspace

/// What a live workspace tracks for one open document besides the session.
struct OpenFile: Sendable {
    var key: FileKey
    /// An empty tree in the file's format, for parsing newer text.
    var format: ParsedSyntaxTree
    /// The revision whose text the workspace indexed.
    var indexedRevision: SourceRevision
    /// `nil` when the file has no copy on disk.
    var savePoint: SavePoint?
    var diskVersion: DiskVersion?
    var conflict: DiskConflict?
    var journal: RecoveryJournal
}
