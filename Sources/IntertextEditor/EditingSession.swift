import Foundation
import IntertextCore
import IntertextText

/// A headless editing session: the open documents, the views on them, and their undo
/// history.
///
/// The session is the one owner of document mutations. It is a value: a host keeps it in
/// one place, such as an actor, applies commands and change sets in order, and hands the
/// documents' immutable snapshots to background analysis and frontends. Every mutation
/// either applies completely and advances the changed documents' revisions, or throws and
/// changes nothing.
public struct EditingSession: Sendable {
    /// The open documents by URI.
    public internal(set) var documents: [URL: SourceDocument] = [:]
    /// The open views by ID.
    public internal(set) var views: [ViewID: EditorView] = [:]
    public internal(set) var history: EditHistory
    /// No document opens at an earlier revision than this, which is past every revision a
    /// closed one had. So work prepared for a document that was closed never fits one that was
    /// opened at the same URI since.
    var firstRevision = SourceRevision.initial
    /// The view whose input method is composing, if any.
    var composingView: ViewID?
    var nextViewID = 0

    public init(historyLimit: HistoryLimit = HistoryLimit()) {
        self.history = EditHistory(limit: historyLimit)
    }

    /// Opens `document`. Throws ``EditError/documentAlreadyOpen(_:)`` when a document with the
    /// same URI is open.
    ///
    /// Once a document was closed, others open at a later revision than the one they were made
    /// with, so read the revision from ``documents``.
    public mutating func open(_ document: SourceDocument) throws(EditError) -> Void {
        let uri = document.identity.uri
        guard self.documents[uri] == nil else {
            throw EditError.documentAlreadyOpen(uri)
        }
        self.documents[uri] = document.revision < self.firstRevision ? SourceDocument(identity: document.identity, text: document.text, revision: self.firstRevision) : document
        self.history.add(document: uri)
    }

    /// Closes the document, its views, and every action in its history. Actions that also
    /// changed other documents are dropped there too, because they can no longer undo as one,
    /// and so are the actions there that could only be undone or redone after them.
    public mutating func close(_ document: URL) -> Void {
        for (id, view) in self.views where view.document == document {
            self.closeView(id)
        }
        if let closed = self.documents.removeValue(forKey: document) {
            self.firstRevision = max(self.firstRevision, closed.revision.next)
        }
        self.history.remove(document: document)
    }

    /// Opens a new view on `document`, with a caret at the start. Throws
    /// ``EditError/unknownDocument(_:)`` when the document isn't open.
    public mutating func openView(on document: URL) throws(EditError) -> ViewID {
        guard self.documents[document] != nil else {
            throw EditError.unknownDocument(document)
        }
        let id = ViewID(self.nextViewID)
        self.nextViewID += 1
        self.views[id] = EditorView(document: document)
        return id
    }

    /// Closes a view, keeping any text it was composing.
    public mutating func closeView(_ view: ViewID) -> Void {
        if self.composingView == view {
            self.finishComposition()
        }
        self.views[view] = nil
    }

    /// Applies a change set: transactions for different documents that apply all together or
    /// not at all, and undo as one action in every document they change.
    ///
    /// Throws ``EditError/duplicateTransaction(_:)`` when two transactions name one document,
    /// ``EditError/unknownDocument(_:)``, ``EditError/staleRevision(_:expected:current:)``
    /// when a document has moved past the transaction's revision, and
    /// ``EditError/invalidEdit(_:_:)`` for invalid replacements. Transactions without
    /// replacements change nothing.
    ///
    /// Returns the changes, one per changed document, in the order of the transactions.
    public mutating func apply(_ transactions: [Transaction]) throws(EditError) -> [DocumentChange] {
        var seen: Set<URL> = []
        for transaction in transactions {
            guard seen.insert(transaction.document).inserted == true else {
                throw EditError.duplicateTransaction(transaction.document)
            }
            if let document = self.documents[transaction.document], document.revision != transaction.expectedRevision {
                throw EditError.staleRevision(transaction.document, expected: transaction.expectedRevision, current: document.revision)
            }
        }
        let (steps, changes) = try self.commit(transactions.map { ($0.document, $0.replacements) })
        self.finishComposition()
        self.history.openAction = nil
        if steps.isEmpty == false {
            self.history.record(steps, kind: .single, view: nil, before: [], after: [])
        }
        return changes
    }

    // MARK: - Internal

    /// Applies each document's replacements in order, all or nothing, and maps the selections
    /// of every view on a changed document. A document whose replacements all change nothing
    /// keeps its revision and is left out of the result.
    mutating func commit(_ edits: [(URL, [TextReplacement])]) throws(EditError) -> ([HistoryStep], [DocumentChange]) {
        var documents = self.documents
        var steps: [HistoryStep] = []
        var changes: [DocumentChange] = []
        for (uri, replacements) in edits {
            guard var document = documents[uri] else {
                throw EditError.unknownDocument(uri)
            }
            // Insertions of nothing, such as a deletion at the start of the text, change nothing.
            if replacements.allSatisfy(\.isEmpty) == true {
                continue
            }
            let previous = document.revision
            let change: TextChange
            do {
                change = try document.replace(replacements)
            }
            catch {
                throw EditError.invalidEdit(uri, error)
            }
            documents[uri] = document
            steps.append(HistoryStep(document: uri, change: change))
            changes.append(DocumentChange(document: uri, previousRevision: previous, revision: document.revision, replacements: change.replacements))
        }
        self.documents = documents
        for step in steps {
            if let text = documents[step.document]?.text {
                for (id, view) in self.views where view.document == step.document {
                    self.views[id]?.selections = Self.normalized(view.selections.map { $0.mapped(through: step.change.replacements).snapped(in: text) })
                }
            }
        }
        return (steps, changes)
    }

    /// The view with `id`, and its document.
    func resolve(_ id: ViewID) throws(EditError) -> (EditorView, SourceDocument) {
        guard let view = self.views[id], let document = self.documents[view.document] else {
            throw EditError.unknownView(id)
        }
        return (view, document)
    }

    /// `selections` in text order, with overlapping ones merged, and carets merged into a
    /// selection or caret they touch.
    static func normalized(_ selections: [Selection]) -> [Selection] {
        let ordered = selections.sorted { ($0.range.lowerBound, $0.range.upperBound) < ($1.range.lowerBound, $1.range.upperBound) }
        var merged: [Selection] = []
        for selection in ordered {
            if let last = merged.last, Self.touches(last, selection) == true {
                let end = max(last.range.upperBound, selection.range.upperBound)
                var union = Selection(anchor: last.range.lowerBound, head: end, affinity: last.affinity)
                if last.anchor > last.head {
                    union = Selection(anchor: end, head: last.range.lowerBound, affinity: last.affinity)
                }
                merged[merged.count - 1] = union
                continue
            }
            merged.append(selection)
        }
        return merged
    }

    /// `true` when `next`, which starts at or after `previous`, overlaps it, or touches it
    /// while one of them is a caret.
    private static func touches(_ previous: Selection, _ next: Selection) -> Bool {
        if next.range.lowerBound < previous.range.upperBound {
            return true
        }
        return next.range.lowerBound == previous.range.upperBound && (previous.isEmpty == true || next.isEmpty == true)
    }
}
