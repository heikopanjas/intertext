import IntertextCore

/// How an incrementally updated snapshot differs from the one it was derived from.
struct SnapshotDerivation: Sendable, Equatable {
    /// The revision of the snapshot it was derived from.
    let previousRevision: SourceRevision
    /// The replaced blocks, as indices into that snapshot.
    let removedBlocks: Range<Int>
    /// The blocks that replace them, as indices into the derived snapshot.
    let insertedBlocks: Range<Int>
}
