import Foundation
import IntertextText

extension EditingSession {

    /// Performs `command` in `view` and returns the changes it made to the view's document:
    /// none for selection and movement commands.
    ///
    /// Any command other than ``EditCommand/setComposition(_:)`` and
    /// ``EditCommand/cancelComposition`` first commits a composition in progress, in any view.
    /// Throws ``EditError/unknownView(_:)``, ``EditError/invalidSelection(_:)`` and
    /// ``EditError/noSelection`` for selections, and ``EditError/undoBlocked(_:)`` when undo
    /// or redo would revert another document's later changes.
    public mutating func perform(_ command: EditCommand, in view: ViewID) throws(EditError) -> [DocumentChange] {
        let (state, document) = try self.resolve(view)
        if command.isComposition == false {
            self.finishComposition()
        }
        switch command {
            case .type(let text):
                return try self.replace(state.selections.map(\.range), with: text, in: view, kind: .typing)
            case .insert(let text):
                return try self.replace(state.selections.map(\.range), with: text, in: view, kind: .single)
            case .insertLineBreak:
                return try self.replace(state.selections.map(\.range), with: document.text.lineTerminator, in: view, kind: .single)
            case .deleteBackward:
                let ranges = state.selections.map { Self.deletionRange(of: $0, in: document.text, forward: false) }
                return try self.replace(Self.merged(ranges), with: "", in: view, kind: .deletion)
            case .deleteForward:
                let ranges = state.selections.map { Self.deletionRange(of: $0, in: document.text, forward: true) }
                return try self.replace(Self.merged(ranges), with: "", in: view, kind: .deletion)
            case .select(let selections):
                try self.select(selections, in: view, text: document.text)
                return []
            case .selectAll:
                try self.select([Selection(anchor: 0, head: document.text.utf8Count)], in: view, text: document.text)
                return []
            case .move(let movement, let extending):
                let moved = state.selections.map { Self.move($0, movement, extending: extending, in: document.text) }
                self.views[view]?.selections = Self.normalized(moved)
                self.history.openAction = nil
                return []
            case .setComposition(let text):
                return try self.compose(text, in: view, state: state)
            case .commitComposition, .endUndoGroup:
                self.history.openAction = nil
                return []
            case .cancelComposition:
                return try self.cancelComposition(in: view)
            case .undo:
                return try self.undo(in: view, document: state.document)
            case .redo:
                return try self.redo(in: view, document: state.document)
        }
    }

    // MARK: - Internal

    /// Replaces `ranges`, in text order, with `text`, puts a caret after each replacement,
    /// and records the change.
    mutating func replace(_ ranges: [Range<Int>], with text: String, in id: ViewID, kind: HistoryActionKind) throws(EditError) -> [DocumentChange] {
        let (view, _) = try self.resolve(id)
        let replacements = ranges.map { TextReplacement(range: $0, text: text) }
        let (steps, changes) = try self.commit([(view.document, replacements)])
        // Without a change, the ranges are carets already: nothing moves.
        let inserted = steps.first.map { $0.change.inverse.map(\.range) } ?? ranges
        let affinities = view.selections.map(\.affinity)
        let carets = inserted.enumerated().map { index, range in
            return Selection.caret(range.upperBound, affinity: affinities[min(index, affinities.count - 1)])
        }
        self.views[id]?.selections = Self.normalized(carets)
        if kind == .composition {
            self.views[id]?.markedRanges = inserted
        }
        if steps.isEmpty == false {
            self.history.record(steps, kind: kind, view: id, before: view.selections, after: carets)
        }
        return changes
    }

    /// Commits a composition in progress: its text stays, and its action closes.
    mutating func finishComposition() -> Void {
        if let id = self.composingView {
            self.views[id]?.markedRanges = []
            self.composingView = nil
            self.history.openAction = nil
        }
    }

    /// The range a deletion removes for `selection`: the selection, or the character before
    /// or after a caret. Empty at the start or end of the text.
    static func deletionRange(of selection: Selection, in text: TextSnapshot, forward: Bool) -> Range<Int> {
        guard selection.isEmpty == true else {
            return selection.range
        }
        let head = selection.head
        if forward == true {
            if let end = text.characterBoundary(after: head) {
                return head ..< end
            }
        }
        else {
            if let start = text.characterBoundary(before: head) {
                return start ..< head
            }
        }
        return head ..< head
    }

    /// `ranges` in text order, with overlapping ones merged. Deletion ranges from carets left
    /// inside a cluster by another view's edit can overlap.
    static func merged(_ ranges: [Range<Int>]) -> [Range<Int>] {
        var merged: [Range<Int>] = []
        for range in ranges.sorted(by: { $0.lowerBound < $1.lowerBound }) {
            if let last = merged.last, range.lowerBound < last.upperBound {
                merged[merged.count - 1] = last.lowerBound ..< max(last.upperBound, range.upperBound)
                continue
            }
            merged.append(range)
        }
        return merged
    }

    /// `selection` after `movement`.
    static func move(_ selection: Selection, _ movement: Movement, extending: Bool, in text: TextSnapshot) -> Selection {
        var head = selection.head
        let collapsing = extending == false && selection.isEmpty == false
        switch movement {
            case .characterBackward:
                if collapsing == true {
                    head = selection.range.lowerBound
                }
                else if let boundary = text.characterBoundary(before: head) {
                    head = boundary
                }
            case .characterForward:
                if collapsing == true {
                    head = selection.range.upperBound
                }
                else if let boundary = text.characterBoundary(after: head) {
                    head = boundary
                }
            case .lineStart:
                if let index = text.lineIndex(at: head), let line = text.line(at: index) {
                    head = line.range.lowerBound
                }
            case .lineEnd:
                if let index = text.lineIndex(at: head), let line = text.line(at: index) {
                    head = line.range.upperBound
                }
            case .documentStart:
                head = 0
            case .documentEnd:
                head = text.utf8Count
        }
        if extending == true {
            return Selection(anchor: selection.anchor, head: head, affinity: selection.affinity)
        }
        return Selection.caret(head, affinity: selection.affinity)
    }

    // MARK: - Private

    private mutating func select(_ selections: [Selection], in id: ViewID, text: TextSnapshot) throws(EditError) -> Void {
        guard selections.isEmpty == false else {
            throw EditError.noSelection
        }
        for selection in selections where text.isCharacterBoundary(selection.anchor) == false || text.isCharacterBoundary(selection.head) == false {
            throw EditError.invalidSelection(selection)
        }
        self.views[id]?.selections = Self.normalized(selections)
        self.history.openAction = nil
    }

    private mutating func compose(_ text: String, in id: ViewID, state: EditorView) throws(EditError) -> [DocumentChange] {
        var ranges = state.markedRanges
        if self.composingView != id {
            self.finishComposition()
            self.history.openAction = nil
            self.composingView = id
            ranges = state.selections.map(\.range)
        }
        return try self.replace(ranges, with: text, in: id, kind: .composition)
    }

    private mutating func cancelComposition(in id: ViewID) throws(EditError) -> [DocumentChange] {
        guard self.composingView == id else {
            return []
        }
        self.composingView = nil
        self.views[id]?.markedRanges = []
        guard let action = self.history.openAction.flatMap({ self.history.actions[$0] }) else {
            return []
        }
        let (_, changes) = try self.commit(action.steps.reversed().map { ($0.document, $0.change.inverse) })
        self.history.remove(action: action.id)
        self.views[id]?.selections = action.selectionsBefore
        return changes
    }
}
