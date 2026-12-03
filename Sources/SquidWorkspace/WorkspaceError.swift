import SquidIndex

/// Errors a workspace reports instead of indexing a file.
public enum WorkspaceError: Error, Sendable, Equatable {
    /// The file's extension isn't `.org`, `.md`, or `.markdown`.
    case unsupportedFormat(FileKey)
}
