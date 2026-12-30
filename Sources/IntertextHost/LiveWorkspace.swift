import Foundation
import IntertextCode
import IntertextCore
import IntertextEditor
import IntertextIndex
import IntertextText
import IntertextWorkspace

/// A workspace and an editing session kept together: the index follows unsaved edits, engine
/// edits become revision-checked change sets, and the host's load, save, and file watching go
/// through one contract.
///
/// Intertext still never touches the disk. The host reads files and reports them, writes the
/// texts in ``SaveRequest``s, applies ``ClosedFileEdit``s, and persists
/// ``RecoveryJournal``s. Files are named by URL here and by `FileKey` in the workspace; the
/// ``roots`` map one to the other. Like the session, a live workspace is a value with one
/// owner that applies requests in order.
public struct LiveWorkspace: Sendable {
    public internal(set) var workspace: Workspace
    public internal(set) var session: EditingSession
    /// The roots, most specific directory first.
    public let roots: [WorkspaceRoot]
    var openFiles: [URL: OpenFile] = [:]
    /// The last ``OpenFile/generation`` given out.
    var lastGeneration = 0
    /// The disk versions of closed files, as last reported.
    var diskVersions: [URL: DiskVersion] = [:]
    /// Open documents edited since the workspace last indexed them.
    public internal(set) var pendingIndexUpdates: Set<URL> = []

    /// - Parameters:
    ///   - roots: The named directories of the workspace.
    ///   - languages: The languages and plain text extensions to recognize.
    ///   - historyLimit: The undo history budget of the session.
    ///   - makeID: Generates new IDs; UUIDs by default.
    public init(
        roots: [WorkspaceRoot],
        languages: LanguageTable = LanguageTable(),
        historyLimit: HistoryLimit = HistoryLimit(),
        makeID: @escaping @Sendable () -> String = { UUID().uuidString.lowercased() }
    ) {
        self.roots = roots.sorted { $0.directory.standardizedFileURL.pathComponents.count > $1.directory.standardizedFileURL.pathComponents.count }
        self.workspace = Workspace(languages: languages, makeID: makeID)
        self.session = EditingSession(historyLimit: historyLimit)
    }

    /// The key of the file at `url` in the most specific root containing it.
    public func fileKey(for url: URL) -> FileKey? {
        let components = url.standardizedFileURL.pathComponents
        for root in self.roots {
            let base = root.directory.standardizedFileURL.pathComponents
            if components.count > base.count, Array(components.prefix(base.count)) == base {
                return FileKey(root: root.name, path: components.dropFirst(base.count).joined(separator: "/"))
            }
        }
        return nil
    }

    /// The URL of `key` in its root.
    public func url(for key: FileKey) -> URL? {
        guard let root = self.roots.first(where: { $0.name == key.root }) else {
            return nil
        }
        return root.directory.appendingPathComponent(key.path, isDirectory: false).standardizedFileURL
    }

    /// Opens the file at `url`, which must lie in a root, with `text`, the host's exact copy
    /// of it, in the session, and indexes that text. `version` is the text's disk version, or
    /// `nil` for a new file with no copy on disk, which counts as unsaved.
    ///
    /// Throws ``HostError/outsideRoots(_:)``, ``HostError/workspace(_:)`` for a format the
    /// workspace can't read, or ``HostError/edit(_:)`` when the document is already open.
    public mutating func open(_ url: URL, text: String, version: DiskVersion?) throws(HostError) -> Void {
        let url = url.standardizedFileURL
        guard let key = self.fileKey(for: url) else {
            throw HostError.outsideRoots(url)
        }
        let tree: ParsedSyntaxTree
        do {
            tree = try self.workspace.parse(text, as: key)
        }
        catch {
            throw HostError.workspace(error)
        }
        let snapshot = TextSnapshot(text)
        let document = SourceDocument(identity: SourceIdentity(uri: url, format: tree.format, language: tree.language), text: snapshot)
        do {
            try self.session.open(document)
        }
        catch {
            throw HostError.edit(error)
        }
        self.workspace.update(file: key, tree: tree)
        // The session decides which revision the document starts at.
        if let revision = self.session.documents[url]?.revision {
            self.openFiles[url] = OpenFile(
                key: key, format: tree.reparsed(""), indexedRevision: revision, savePoint: version == nil ? nil : SavePoint(revision: revision, text: snapshot),
                diskVersion: version, conflict: nil, generation: self.nextGeneration(), journal: RecoveryJournal(document: url, base: text, embeddingBase: version == nil))
        }
        self.diskVersions[url] = nil
    }

    /// Opens the file at `url` like ``open(_:text:version:)`` and replays `journal` on it as
    /// one undoable change, leaving the document unsaved.
    /// - Parameters:
    ///   - url: The file; it must lie in a root.
    ///   - text: The file's text on disk, which must be the journal's base unless the
    ///     journal embeds its own.
    ///   - version: The text's disk version; `nil` when the file has no copy on disk.
    ///   - journal: The persisted journal of this very file.
    /// - Returns: The change that restored the unsaved edits; empty when there were none.
    /// - Throws: ``HostError/recoveryFailed(_:)`` when the journal is another file's, `text` isn't
    ///   its base, or it doesn't apply, and the errors of ``open(_:text:version:)``; then nothing
    ///   is opened.
    public mutating func open(_ url: URL, text: String, version: DiskVersion?, recovering journal: RecoveryJournal) throws(HostError) -> [DocumentChange] {
        // Another file can have the same base, such as an empty one.
        guard journal.document.standardizedFileURL == url.standardizedFileURL, let recovered = journal.recoveredText(from: text) else {
            throw HostError.recoveryFailed(url.standardizedFileURL)
        }
        try self.open(url, text: text, version: version)
        var changes: [DocumentChange] = []
        if let document = self.session.documents[url.standardizedFileURL] {
            changes = self.replaceText(of: document, with: recovered)
        }
        self.record(changes)
        return changes
    }

    /// Closes the document and its views, discarding unsaved edits; save or ask first. The
    /// index follows the file on disk again, with the text of a pending conflict if there is
    /// one, or drops it when it has no copy on disk.
    public mutating func close(_ url: URL) -> Void {
        let url = url.standardizedFileURL
        guard let file = self.openFiles[url] else {
            return
        }
        self.session.close(url)
        self.openFiles[url] = nil
        self.pendingIndexUpdates.remove(url)
        if let conflict = file.conflict {
            self.workspace.update(file: file.key, tree: file.format.reparsed(conflict.text))
            self.diskVersions[url] = conflict.version
        }
        else if let savePoint = file.savePoint {
            self.workspace.update(file: file.key, tree: file.format.reparsed(savePoint.text.string))
            self.diskVersions[url] = file.diskVersion
        }
        else {
            self.workspace.remove(file: file.key)
        }
    }

    /// Opens a view on an open document; see `EditingSession.openView(on:)`.
    public mutating func openView(on url: URL) throws(EditError) -> ViewID {
        return try self.session.openView(on: url.standardizedFileURL)
    }

    /// Closes a view; see `EditingSession.closeView(_:)`.
    public mutating func closeView(_ view: ViewID) -> Void {
        self.session.closeView(view)
    }

    /// Whether the document has edits that its file doesn't: whether its bytes differ from the
    /// text it was last loaded from or saved as. A document undone back to that text is clean
    /// again; one without a copy on disk is always unsaved.
    ///
    /// A ``conflict(in:)`` stays when the document gets clean. Nothing is left to keep then, so
    /// the host takes the file's text with ``resolveConflict(in:keepingEdits:)``.
    public func isDirty(_ url: URL) -> Bool {
        let url = url.standardizedFileURL
        guard let file = self.openFiles[url], let document = self.session.documents[url] else {
            return false
        }
        guard let savePoint = file.savePoint else {
            return true
        }
        if savePoint.revision == document.revision {
            return false
        }
        return savePoint.text.isIdentical(to: document.text.string) == false
    }

    /// The unsaved edits of an open document, for the host to persist.
    public func recoveryJournal(for url: URL) -> RecoveryJournal? {
        return self.openFiles[url.standardizedFileURL]?.journal
    }

    /// The disk version Intertext last knew for the file, open or closed.
    public func diskVersion(of url: URL) -> DiskVersion? {
        let url = url.standardizedFileURL
        if let file = self.openFiles[url] {
            return file.diskVersion
        }
        return self.diskVersions[url]
    }

    /// The pending conflict between the open document's unsaved edits and its file on disk.
    public func conflict(in url: URL) -> DiskConflict? {
        return self.openFiles[url.standardizedFileURL]?.conflict
    }

    // MARK: - Internal

    mutating func nextGeneration() -> Int {
        self.lastGeneration += 1
        return self.lastGeneration
    }

    /// Replaces the open document's text with `text` as one minimal change.
    mutating func replaceText(of document: SourceDocument, with text: String) -> [DocumentChange] {
        let replacement = TextReplacement.difference(from: document.text.string, to: text)
        let transaction = Transaction(document: document.identity.uri, expectedRevision: document.revision, replacements: [replacement])
        var changes: [DocumentChange] = []
        // The transaction is for the current revision and one valid replacement, so it applies.
        if let applied = try? self.session.apply([transaction]) {
            changes = applied
        }
        return changes
    }

    /// Journals the changes and marks their documents for reindexing.
    mutating func record(_ changes: [DocumentChange]) -> Void {
        for change in changes {
            self.openFiles[change.document]?.journal.entries.append(RecoveryEntry(revision: change.revision, replacements: change.replacements))
            self.pendingIndexUpdates.insert(change.document)
        }
    }
}
