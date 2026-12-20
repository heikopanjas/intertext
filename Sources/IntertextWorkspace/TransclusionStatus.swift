import IntertextIndex

/// Whether a transclusion's content was expanded, and if not, why. Anything but `.expanded`
/// renders as a link.
public enum TransclusionStatus: Sendable, Equatable {
    case expanded
    /// The target doesn't resolve; it renders as a broken reference with this reason.
    case unresolved(UnresolvedReason)
    /// The target is an external URL, which Intertext doesn't fetch.
    case externalURL
    /// The target is already being expanded further up, such as A transcluding B transcluding A.
    case cycle
    /// The expansion is nested deeper than the caller's limit.
    case depthLimit
}
