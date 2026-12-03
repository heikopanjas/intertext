/// Why a move plan proposes, or can't propose, an edit for a link.
public enum LinkUpdateReason: Sendable, Equatable {
    /// The link's path is rewritten so it still names the same file.
    case rewritePath
    /// A path can't name the target across roots, so the link becomes an `id:` link.
    case convertToID
    /// A path can't follow across roots and the link has an anchor, which an `id:` link to the
    /// document would lose. No edit is proposed.
    case anchorCannotFollow
    /// A path can't follow across roots and the target has no usable ID to convert to. No edit
    /// is proposed.
    case noUsableID
}
