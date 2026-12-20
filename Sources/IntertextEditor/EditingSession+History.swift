import Foundation

extension EditingSession {

    /// Undoes the latest action in `document`, performed from view `id`.
    mutating func undo(in id: ViewID, document: URL) throws(EditError) -> [DocumentChange] {
        self.history.openAction = nil
        guard let action = self.history.undoable(in: document) else {
            return []
        }
        for other in action.documents where self.history.undoStacks[other]?.last != action.id {
            throw EditError.undoBlocked(other)
        }
        let (_, changes) = try self.commit(action.steps.reversed().map { ($0.document, $0.change.inverse) })
        self.history.didUndo(action)
        if action.selectionsBefore.isEmpty == false {
            self.views[id]?.selections = action.selectionsBefore
        }
        return changes
    }

    /// Redoes the latest undone action in `document`, performed from view `id`.
    mutating func redo(in id: ViewID, document: URL) throws(EditError) -> [DocumentChange] {
        self.history.openAction = nil
        guard let action = self.history.redoable(in: document) else {
            return []
        }
        for other in action.documents where self.history.redoStacks[other]?.last != action.id {
            throw EditError.undoBlocked(other)
        }
        let (_, changes) = try self.commit(action.steps.map { ($0.document, $0.change.replacements) })
        self.history.didRedo(action)
        if action.selectionsAfter.isEmpty == false {
            self.views[id]?.selections = action.selectionsAfter
        }
        return changes
    }
}
