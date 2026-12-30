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
    /// Changes with everything the host reports about the file on disk, and with every opening,
    /// so a save that started before is told apart.
    var generation: Int
    var journal: RecoveryJournal
}
