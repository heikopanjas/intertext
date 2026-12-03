import Foundation

/// One undoable action: the steps it applied, in order, possibly in several documents, and
/// the acting view's selections around it.
struct HistoryAction: Sendable, Equatable {
    let id: Int
    let kind: HistoryActionKind
    /// The view that performed the action, or `nil` for a change set.
    let view: ViewID?
    var steps: [HistoryStep]
    let selectionsBefore: [Selection]
    var selectionsAfter: [Selection]

    /// The documents the action changed, in the order it first changed them.
    var documents: [URL] {
        var documents: [URL] = []
        for step in self.steps where documents.contains(step.document) == false {
            documents.append(step.document)
        }
        return documents
    }

    var cost: Int {
        return self.steps.reduce(0) { $0 + $1.cost }
    }
}
