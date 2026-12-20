import IntertextEditor

/// What a live workspace did with a file the host reported as changed or removed on disk.
public enum DiskChange: Sendable, Equatable {
    /// The file isn't open; the index now follows the new text.
    case indexed
    /// The file is open and already has this text; it is now saved at this version.
    case unchanged
    /// The file was open without unsaved edits; it now shows the new text, through these
    /// changes, which views and analysis follow like any edit.
    case reloaded([DocumentChange])
    /// The file is open with unsaved edits, which are kept. Resolve it with
    /// `LiveWorkspace.resolveConflict(in:keepingEdits:)`.
    case conflict
    /// The file isn't open; it left the index.
    case removed
    /// The file is open; it stays open and indexed, and counts as unsaved until saved again.
    case removedWhileOpen
}
