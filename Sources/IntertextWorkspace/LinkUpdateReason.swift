/// Why a move plan proposes, or can't propose, an edit for a link.
public enum LinkUpdateReason: Sendable, Equatable {
    /// The link's path is rewritten so it still names the same file.
    case rewritePath
    /// A path can't name the target across roots, so the link becomes an `id:` link.
    case convertToID
    /// A path can't follow across roots and the link's anchor matches nothing, so there is no
    /// heading or block to convert to. No edit is proposed.
    case anchorCannotFollow
    /// A path can't follow across roots and the target has no usable ID and can't get one: a
    /// document whose ID is unusable, an unindexed file, or an org list item. No edit is
    /// proposed.
    case noUsableID
}
