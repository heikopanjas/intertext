import IntertextIndex

/// One link a move affects, and what to do about it.
public struct LinkUpdate: Sendable, Equatable {
    /// The link as indexed before the move.
    public var link: DocumentLink
    public var reason: LinkUpdateReason
    /// The edits that keep the link pointing at its target. Empty when no edit can.
    public var edits: [FileEdit]
    /// What the link resolves to after the move when its edits aren't applied.
    public var targetIfSkipped: LinkTarget

    public init(link: DocumentLink, reason: LinkUpdateReason, edits: [FileEdit], targetIfSkipped: LinkTarget) {
        self.link = link
        self.reason = reason
        self.edits = edits
        self.targetIfSkipped = targetIfSkipped
    }
}
