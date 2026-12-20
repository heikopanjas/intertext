import Foundation
import IntertextCore

/// A presentation snapshot replaced the previous one. Blocks outside the changed ranges are
/// equal in both, apart from their source offsets, so a frontend lays out only the changed
/// ones again.
public struct PresentationUpdate: Sendable, Equatable {
    public let document: URL
    /// The revision of the replaced snapshot, or `nil` for the first one.
    public let previousRevision: SourceRevision?
    public let revision: SourceRevision
    /// The replaced blocks, as indices into the previous snapshot.
    public let removedBlocks: Range<Int>
    /// The blocks that replace them, as indices into the new snapshot.
    public let insertedBlocks: Range<Int>

    public init(document: URL, previousRevision: SourceRevision?, revision: SourceRevision, removedBlocks: Range<Int>, insertedBlocks: Range<Int>) {
        self.document = document
        self.previousRevision = previousRevision
        self.revision = revision
        self.removedBlocks = removedBlocks
        self.insertedBlocks = insertedBlocks
    }
}
