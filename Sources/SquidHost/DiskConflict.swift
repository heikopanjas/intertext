/// A file that changed on disk while its open document had unsaved edits.
public struct DiskConflict: Sendable, Equatable {
    /// The file's text on disk.
    public var text: String
    public var version: DiskVersion

    public init(text: String, version: DiskVersion) {
        self.text = text
        self.version = version
    }
}
