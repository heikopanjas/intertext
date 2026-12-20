import IntertextCore
import IntertextText

/// The text of a document's file on disk, as last loaded, saved, or reloaded.
struct SavePoint: Sendable {
    /// The session revision with that text; `nil` when no revision had it, such as after
    /// keeping unsaved edits over a file changed on disk.
    var revision: SourceRevision?
    var text: TextSnapshot
}
