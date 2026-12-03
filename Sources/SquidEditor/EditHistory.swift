import Foundation

/// The undo history of an `EditingSession`.
///
/// Each document has its own undo and redo stacks, so undo in one document never reverts
/// another document's typing. An action that changed several documents sits on the stack of
/// each, and undoes or redoes in all of them at once, only while it is the latest action in
/// every one.
public struct EditHistory: Sendable, Equatable {
    public let limit: HistoryLimit
    var actions: [Int: HistoryAction] = [:]
    /// Action IDs, oldest first.
    var order: [Int] = []
    var undoStacks: [URL: [Int]] = [:]
    var redoStacks: [URL: [Int]] = [:]
    /// The action the next typing, deletion, or composition change may merge into.
    var openAction: Int?
    var nextID = 0
    /// The text all actions retain, in UTF-8 bytes.
    public internal(set) var retainedBytes = 0

    init(limit: HistoryLimit) {
        self.limit = limit
    }

    /// How many actions the history keeps, across all documents.
    public var actionCount: Int {
        return self.order.count
    }

    public func canUndo(in document: URL) -> Bool {
        return self.undoStacks[document]?.isEmpty == false
    }

    public func canRedo(in document: URL) -> Bool {
        return self.redoStacks[document]?.isEmpty == false
    }

    // MARK: - Internal

    mutating func add(document: URL) -> Void {
        self.undoStacks[document] = []
        self.redoStacks[document] = []
    }

    /// Forgets the document and every action that changed it.
    mutating func remove(document: URL) -> Void {
        if let undo = self.undoStacks[document], let redo = self.redoStacks[document] {
            for id in undo + redo {
                self.remove(action: id)
            }
        }
        self.undoStacks[document] = nil
        self.redoStacks[document] = nil
    }

    /// Records a new action with `step`, or merges the step into the open action when it is
    /// of the same kind from the same view. A new action clears the redo stacks of the
    /// documents it changes.
    mutating func record(_ steps: [HistoryStep], kind: HistoryActionKind, view: ViewID?, before: [Selection], after: [Selection]) -> Void {
        if let id = self.openAction, var action = self.actions[id], action.kind == kind, action.view == view {
            action.steps += steps
            action.selectionsAfter = after
            self.actions[id] = action
            self.retainedBytes += steps.reduce(0) { $0 + $1.cost }
            self.evict()
            return
        }
        let action = HistoryAction(id: self.nextID, kind: kind, view: view, steps: steps, selectionsBefore: before, selectionsAfter: after)
        self.nextID += 1
        for document in action.documents {
            if let redo = self.redoStacks[document] {
                for id in redo {
                    self.remove(action: id)
                }
            }
            self.undoStacks[document]?.append(action.id)
        }
        self.actions[action.id] = action
        self.order.append(action.id)
        self.retainedBytes += action.cost
        self.openAction = kind == .single ? nil : action.id
        self.evict()
    }

    /// The action to undo in `document`, if any.
    func undoable(in document: URL) -> HistoryAction? {
        return self.undoStacks[document]?.last.flatMap { self.actions[$0] }
    }

    /// The action to redo in `document`, if any.
    func redoable(in document: URL) -> HistoryAction? {
        return self.redoStacks[document]?.last.flatMap { self.actions[$0] }
    }

    /// Moves `action` from the top of its documents' undo stacks to their redo stacks.
    mutating func didUndo(_ action: HistoryAction) -> Void {
        for document in action.documents {
            self.undoStacks[document]?.removeLast()
            self.redoStacks[document]?.append(action.id)
        }
    }

    /// Moves `action` from the top of its documents' redo stacks to their undo stacks.
    mutating func didRedo(_ action: HistoryAction) -> Void {
        for document in action.documents {
            self.redoStacks[document]?.removeLast()
            self.undoStacks[document]?.append(action.id)
        }
    }

    /// Forgets an action everywhere.
    mutating func remove(action id: Int) -> Void {
        if let action = self.actions.removeValue(forKey: id) {
            self.retainedBytes -= action.cost
        }
        self.order.removeAll { $0 == id }
        for document in self.undoStacks.keys {
            self.undoStacks[document]?.removeAll { $0 == id }
            self.redoStacks[document]?.removeAll { $0 == id }
        }
        if self.openAction == id {
            self.openAction = nil
        }
    }

    /// Drops the oldest actions until the history fits its limit, keeping the newest.
    private mutating func evict() -> Void {
        while self.order.count > 1, self.order.count > self.limit.actions || self.retainedBytes > self.limit.bytes {
            self.remove(action: self.order[0])
        }
    }
}
