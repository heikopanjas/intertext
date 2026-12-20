/// The host's token for one version of a file on disk, such as its modification date and
/// size, or a content hash. Intertext only compares tokens; it never reads files.
public struct DiskVersion: Sendable, Hashable, Codable {
    public var value: String

    public init(_ value: String) {
        self.value = value
    }
}
