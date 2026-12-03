/// The version of a source document's text.
///
/// Every change to a document's text gives it the next revision, so two snapshots with the
/// same revision of the same document hold the same text. Analysis results, edits, and
/// presentation snapshots carry the revision they were computed from; a consumer compares it
/// with the current revision to reject stale work.
public struct SourceRevision: Sendable, Hashable, Comparable, Codable {
    /// The revision a newly loaded document starts at.
    public static let initial = SourceRevision(0)

    public let value: Int

    public init(_ value: Int) {
        self.value = value
    }

    /// The revision after this one.
    public var next: SourceRevision {
        return SourceRevision(self.value + 1)
    }

    public static func < (lhs: SourceRevision, rhs: SourceRevision) -> Bool {
        return lhs.value < rhs.value
    }
}
