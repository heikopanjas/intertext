/// Why a link doesn't resolve.
public enum UnresolvedReason: Sendable, Equatable {
    /// No indexed file or ID matches.
    case notFound
    /// More than one document, heading, or fragment claims the ID.
    case ambiguousID
    /// The document resolves, but no heading or block matches the anchor.
    case anchorNotFound
    /// A path's `..` segments leave the linking document's root.
    case outsideRoot
    /// A URL address that doesn't parse as a URL.
    case invalidURL
}
