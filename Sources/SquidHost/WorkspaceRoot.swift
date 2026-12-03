import Foundation

/// A named directory whose files form one workspace root, such as a notes folder.
public struct WorkspaceRoot: Sendable, Hashable {
    /// The root's name in `FileKey`s, such as `notes`.
    public var name: String
    /// The directory the root's paths are relative to.
    public var directory: URL

    public init(name: String, directory: URL) {
        self.name = name
        self.directory = directory
    }
}
