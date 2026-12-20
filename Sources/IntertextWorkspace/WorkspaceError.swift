import IntertextIndex

/// Errors a workspace reports instead of indexing a file.
public enum WorkspaceError: Error, Sendable, Equatable {
    /// The file isn't org, Markdown, plain text, or a language in the workspace's table.
    case unsupportedFormat(FileKey)
    /// The workspace has no file with this key.
    case unknownFile(FileKey)
    /// No list item with a checkbox contains this UTF-8 offset of the file.
    case noCheckbox(FileKey, offset: Int)
}
