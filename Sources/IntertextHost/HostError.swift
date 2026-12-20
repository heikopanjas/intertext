import Foundation
import IntertextEditor
import IntertextWorkspace

/// Why a live workspace rejected a request. A rejected request changes nothing.
public enum HostError: Error, Sendable, Equatable {
    /// The URL isn't inside any workspace root.
    case outsideRoots(URL)
    /// No workspace root has this name.
    case unknownRoot(String)
    /// The workspace can't read the file.
    case workspace(WorkspaceError)
    /// The editing session rejected the request.
    case edit(EditError)
    /// The recovery journal doesn't start from the given text, or its edits don't apply.
    case recoveryFailed(URL)
}
