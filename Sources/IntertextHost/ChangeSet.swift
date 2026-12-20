import IntertextEditor

/// Engine edits, such as ID insertions or a move plan, split by where they apply: open
/// documents through their editing session, closed files through the host.
///
/// The transactions are checked against the revision the workspace indexed, so they are
/// rejected as stale if the document changed since. Applying them and the closed-file edits
/// can't be one atomic step, since only the host writes files.
public struct ChangeSet: Sendable, Equatable {
    /// One transaction per open document, for `LiveWorkspace.apply(_:)`.
    public var transactions: [Transaction]
    /// One edit per closed file, for the host.
    public var closedFileEdits: [ClosedFileEdit]

    public init(transactions: [Transaction] = [], closedFileEdits: [ClosedFileEdit] = []) {
        self.transactions = transactions
        self.closedFileEdits = closedFileEdits
    }
}
