/// Compact metadata for an indexed file.
public struct DocumentSummary: Sendable, Equatable {
    public var file: FileKey
    public var id: DocumentID?
    /// The `title` metadata entry, or else the first heading's plain text.
    public var title: String?

    public init(file: FileKey, id: DocumentID? = nil, title: String? = nil) {
        self.file = file
        self.id = id
        self.title = title
    }
}
