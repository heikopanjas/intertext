import IntertextIndex

/// Errors a workspace reports instead of indexing a file.
public enum WorkspaceError: Error, Sendable, Equatable {
    /// The file isn't org, Markdown, plain text, or a language in the workspace's table.
    case unsupportedFormat(FileKey)
}
