/// A resolved document: the file it lives in, and its ID if it has a usable one.
public struct DocumentRef: Sendable, Hashable {
    public var file: FileKey
    public var id: DocumentID?

    public init(file: FileKey, id: DocumentID? = nil) {
        self.file = file
        self.id = id
    }
}
