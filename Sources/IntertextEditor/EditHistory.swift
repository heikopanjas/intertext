import Foundation

/// The undo history of an `EditingSession`.
///
/// Each document has its own undo and redo stacks, so undo in one document never reverts
/// another document's typing. An action that changed several documents sits on the stack of
/// each, and undoes or redoes in all of them at once, only while it is the latest action in
/// every one.
///
/// Each step's offsets fit only the text the step next to it leaves. So an action that is
/// lost takes along what needs it: the older undo steps, or the later redo steps, of every
/// document it changed.
public struct EditHistory: Sendable, Equatable {
    public let limit: HistoryLimit
    var actions: [Int: HistoryAction] = [:]
    /// Action IDs, oldest first.
    var order: [Int] = []
    var undoStacks: [URL: [Int]] = [:]
    var redoStacks: [URL: [Int]] = [:]
    /// The action the next typing, deletion, or composition change may merge into, while the
    /// history still has it.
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

    /// Forgets the document, every action that changed it, and what needs those elsewhere.
    mutating func remove(document: URL) -> Void {
        if let undo = self.undoStacks[document], let redo = self.redoStacks[document] {
            self.invalidate(undo + redo)
        }
        self.undoStacks[document] = nil
        self.redoStacks[document] = nil
    }

    /// Records a new action with `step`, or merges the step into the open action when it is
    /// of the same kind from the same view. A new action clears the redo stacks of the
    /// documents it changes, and what needs those redo steps elsewhere.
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
        let documents = action.documents
        self.invalidate(documents.compactMap { self.redoStacks[$0] }.flatMap(\.self))
        for document in documents {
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

    /// Forgets `action`, the latest in its documents, once its changes are taken back. What
    /// is older starts from the text that is there again, so it stays.
    mutating func didRevert(_ action: HistoryAction) -> Void {
        for document in action.documents {
            self.undoStacks[document]?.removeLast()
        }
        self.actions[action.id] = nil
        self.order.removeAll { $0 == action.id }
        self.retainedBytes -= action.cost
        self.openAction = nil
    }

    /// Forgets actions whose changes stay as they are, undone or not, with every action that
    /// can't be replayed without them, in all documents.
    private mutating func invalidate(_ ids: [Int]) -> Void {
        var pending = ids
        var lost: Set<Int> = []
        while let id = pending.popLast() {
            if let action = self.actions.removeValue(forKey: id) {
                lost.insert(id)
                self.retainedBytes -= action.cost
                for document in action.documents {
                    pending += Self.cut(&self.undoStacks[document], through: id)
                    pending += Self.cut(&self.redoStacks[document], through: id)
                }
            }
        }
        if lost.isEmpty == false {
            self.order.removeAll { lost.contains($0) }
        }
    }

    /// Takes `id` and everything below it off a stack, which is reached only through `id`.
    private static func cut(_ stack: inout [Int]?, through id: Int) -> [Int] {
        guard let steps = stack, let index = steps.firstIndex(of: id) else {
            return []
        }
        stack = Array(steps[(index + 1)...])
        return Array(steps[..<index])
    }

    /// Drops the oldest actions until the history fits its limit, keeping the newest, which
    /// nothing older can take along: it is on top of its undo stacks.
    private mutating func evict() -> Void {
        while self.order.count > 1, self.order.count > self.limit.actions || self.retainedBytes > self.limit.bytes {
            self.invalidate([self.order[0]])
        }
    }
}
