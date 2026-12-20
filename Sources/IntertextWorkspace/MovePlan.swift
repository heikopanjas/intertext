import IntertextIndex

/// The edits a file move calls for. Intertext can't ask anyone, so it proposes; the caller decides
/// which updates to apply.
///
/// Edits to the moved file are expressed against its new key and its unchanged content.
public struct MovePlan: Sendable, Equatable {
    public var from: FileKey
    public var to: FileKey
    /// The affected links, sorted by the source file and position each was indexed at.
    public var updates: [LinkUpdate]
    /// ID insertions that `convertToID` updates rely on, one per document, heading, or block,
    /// sorted by file and position. Apply the one for a conversion's target before or together
    /// with the conversion.
    public var idInsertions: [FileEdit]

    public init(from: FileKey, to: FileKey, updates: [LinkUpdate] = [], idInsertions: [FileEdit] = []) {
        self.from = from
        self.to = to
        self.updates = updates
        self.idInsertions = idInsertions
    }
}
