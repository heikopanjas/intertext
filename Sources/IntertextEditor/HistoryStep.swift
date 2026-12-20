import Foundation
import IntertextText

/// One applied change to one document, as history keeps it.
struct HistoryStep: Sendable, Equatable {
    let document: URL
    let change: TextChange

    /// The text the step retains, in UTF-8 bytes.
    var cost: Int {
        return (self.change.replacements + self.change.inverse).reduce(0) { $0 + $1.text.utf8.count }
    }
}
