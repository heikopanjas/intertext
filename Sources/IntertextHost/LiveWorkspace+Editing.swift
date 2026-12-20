import Foundation
import IntertextEditor
import IntertextIndex
import IntertextText
import IntertextWorkspace

/// Edits through the session, and the index following them.
extension LiveWorkspace {
    /// Performs an editor command; see `EditingSession.perform(_:in:)`. The changed documents
    /// are journaled and wait in ``pendingIndexUpdates`` for ``updateIndex()``.
    public mutating func perform(_ command: EditCommand, in view: ViewID) throws(EditError) -> [DocumentChange] {
        let changes = try self.session.perform(command, in: view)
        self.record(changes)
        return changes
    }

    /// Applies a change set to open documents; see `EditingSession.apply(_:)`. The changed
    /// documents are journaled and wait in ``pendingIndexUpdates`` for ``updateIndex()``.
    public mutating func apply(_ transactions: [Transaction]) throws(EditError) -> [DocumentChange] {
        let changes = try self.session.apply(transactions)
        self.record(changes)
        return changes
    }

    /// Indexes the current text of every document edited since it was last indexed, such as
    /// when typing pauses. Until then, the index and the change sets computed from it describe
    /// the older revision, and the session rejects those change sets as stale.
    /// - Returns: The documents indexed, by URL.
    @discardableResult
    public mutating func updateIndex() -> [URL] {
        let urls = self.pendingIndexUpdates.sorted { $0.absoluteString < $1.absoluteString }
        for url in urls {
            if let file = self.openFiles[url], let document = self.session.documents[url] {
                self.workspace.update(file: file.key, tree: file.format.reparsed(document.text.string))
                self.openFiles[url]?.indexedRevision = document.revision
            }
        }
        self.pendingIndexUpdates = []
        return urls
    }

    /// Splits workspace edits, such as a move plan's or ``idInsertionChanges()``, into one
    /// transaction per open document, at the revision the workspace indexed, and one
    /// ``ClosedFileEdit`` per closed file, at the disk version it indexed. Throws
    /// ``HostError/unknownRoot(_:)`` for a key outside the roots.
    public func changeSet(for edits: [FileEdit]) throws(HostError) -> ChangeSet {
        var groups: [(key: FileKey, replacements: [TextReplacement])] = []
        for edit in edits {
            if let index = groups.firstIndex(where: { $0.key == edit.file }) {
                groups[index].replacements.append(TextReplacement(edit.edit))
            }
            else {
                groups.append((edit.file, [TextReplacement(edit.edit)]))
            }
        }
        var changeSet = ChangeSet()
        for group in groups {
            guard let url = self.url(for: group.key) else {
                throw HostError.unknownRoot(group.key.root)
            }
            if let file = self.openFiles[url] {
                changeSet.transactions.append(Transaction(document: url, expectedRevision: file.indexedRevision, replacements: group.replacements))
            }
            else {
                changeSet.closedFileEdits.append(ClosedFileEdit(file: url, expectedVersion: self.diskVersions[url], replacements: group.replacements))
            }
        }
        return changeSet
    }

    /// The pending provisional ID insertions of org and Markdown files as a change set, for
    /// the host to apply as routine maintenance.
    public func idInsertionChanges() throws(HostError) -> ChangeSet {
        return try self.changeSet(for: self.workspace.idInsertions)
    }
}
