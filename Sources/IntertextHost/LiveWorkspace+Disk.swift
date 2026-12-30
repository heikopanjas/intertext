import Foundation
import IntertextCore
import IntertextEditor
import IntertextText
import IntertextWorkspace

/// The host contract for files on disk: changes the host's watcher sees, and saves.
extension LiveWorkspace {
    /// Reports the text of the file at `url` on disk, at `version`: when the host first scans
    /// the workspace, and whenever its watcher sees a change.
    ///
    /// A closed file is indexed. An open document without unsaved edits reloads the new text
    /// as one minimal change. An open document with unsaved edits keeps them, and the change
    /// waits as a ``DiskConflict``: Intertext never overwrites unsaved edits.
    public mutating func fileChanged(at url: URL, text: String, version: DiskVersion) throws(HostError) -> DiskChange {
        let url = url.standardizedFileURL
        guard let key = self.fileKey(for: url) else {
            throw HostError.outsideRoots(url)
        }
        guard var file = self.openFiles[url], let document = self.session.documents[url] else {
            let tree: ParsedSyntaxTree
            do {
                tree = try self.workspace.parse(text, as: key)
            }
            catch {
                throw HostError.workspace(error)
            }
            self.workspace.update(file: key, tree: tree)
            self.diskVersions[url] = version
            return .indexed
        }
        if document.text.isIdentical(to: text) == true {
            file.savePoint = SavePoint(revision: document.revision, text: document.text)
            file.diskVersion = version
            file.conflict = nil
            file.generation = self.nextGeneration()
            file.journal = RecoveryJournal(document: url, base: text)
            self.openFiles[url] = file
            return .unchanged
        }
        if self.isDirty(url) == true {
            file.conflict = DiskConflict(text: text, version: version)
            file.generation = self.nextGeneration()
            self.openFiles[url] = file
            return .conflict
        }
        return .reloaded(self.reload(url, text: text, version: version))
    }

    /// Reports that the file at `url` is gone from disk. A closed file leaves the index; an
    /// open document stays open and indexed and counts as unsaved, with its current text as
    /// the journal's embedded base.
    public mutating func fileRemoved(at url: URL) throws(HostError) -> DiskChange {
        let url = url.standardizedFileURL
        guard let key = self.fileKey(for: url) else {
            throw HostError.outsideRoots(url)
        }
        guard var file = self.openFiles[url], let document = self.session.documents[url] else {
            self.workspace.remove(file: key)
            self.diskVersions[url] = nil
            return .removed
        }
        file.savePoint = nil
        file.diskVersion = nil
        file.conflict = nil
        file.generation = self.nextGeneration()
        file.journal = RecoveryJournal(document: url, base: document.text.string, embeddingBase: true)
        self.openFiles[url] = file
        return .removedWhileOpen
    }

    /// Settles a ``DiskConflict``: keep the unsaved edits, so the next save overwrites the
    /// file, or take the file's text, as one undoable change.
    /// - Returns: The changes made to the document; empty when keeping the edits or when
    ///   there is no conflict.
    public mutating func resolveConflict(in url: URL, keepingEdits: Bool) -> [DocumentChange] {
        let url = url.standardizedFileURL
        guard var file = self.openFiles[url], let conflict = file.conflict, let document = self.session.documents[url] else {
            return []
        }
        guard keepingEdits == true else {
            return self.reload(url, text: conflict.text, version: conflict.version)
        }
        // The file on disk is the new base; the journal rebuilds the edits on top of it.
        let difference = TextReplacement.difference(from: conflict.text, to: document.text.string)
        file.savePoint = SavePoint(revision: nil, text: TextSnapshot(conflict.text))
        file.diskVersion = conflict.version
        file.conflict = nil
        file.generation = self.nextGeneration()
        file.journal = RecoveryJournal(document: url, base: conflict.text, entries: [RecoveryEntry(revision: document.revision, replacements: [difference])])
        self.openFiles[url] = file
        return []
    }

    /// What the host writes to save the document at `url`; `nil` when it isn't open.
    public func saveRequest(for url: URL) -> SaveRequest? {
        let url = url.standardizedFileURL
        guard let file = self.openFiles[url], let document = self.session.documents[url] else {
            return nil
        }
        return SaveRequest(document: url, text: document.text, revision: document.revision, expectedVersion: file.diskVersion, generation: file.generation)
    }

    /// Records that the host wrote `request` to disk as `version`. The document is saved at
    /// the request's revision; edits made since stay unsaved and journaled.
    /// - Returns: `false` when the request is out of date, which changes nothing: the file was
    ///   reported to have changed since, another save finished, or this one did already, or the
    ///   document was closed, perhaps to be opened again. Report the file as it is now with
    ///   ``fileChanged(at:text:version:)`` instead.
    @discardableResult
    public mutating func didSave(_ request: SaveRequest, version: DiskVersion) -> Bool {
        guard var file = self.openFiles[request.document], file.generation == request.generation else {
            return false
        }
        file.savePoint = SavePoint(revision: request.revision, text: request.text)
        file.diskVersion = version
        file.generation = self.nextGeneration()
        file.journal = RecoveryJournal(document: request.document, base: request.text.string, entries: file.journal.entries.filter { $0.revision > request.revision })
        self.openFiles[request.document] = file
        return true
    }

    /// Shows `text` from disk at `version` in the open document, saved and unjournaled.
    private mutating func reload(_ url: URL, text: String, version: DiskVersion) -> [DocumentChange] {
        var changes: [DocumentChange] = []
        if let document = self.session.documents[url] {
            changes = self.replaceText(of: document, with: text)
        }
        self.record(changes)
        if var file = self.openFiles[url], let document = self.session.documents[url] {
            file.savePoint = SavePoint(revision: document.revision, text: document.text)
            file.diskVersion = version
            file.conflict = nil
            file.generation = self.nextGeneration()
            file.journal = RecoveryJournal(document: url, base: text)
            self.openFiles[url] = file
        }
        return changes
    }
}
