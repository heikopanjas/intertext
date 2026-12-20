import Foundation
import IntertextCore
import IntertextText

/// Why a session rejected a command or change set. A rejected request changes nothing.
public enum EditError: Error, Sendable, Equatable {
    /// No open document has this URI.
    case unknownDocument(URL)
    /// A document with this URI is already open.
    case documentAlreadyOpen(URL)
    /// No open view has this ID.
    case unknownView(ViewID)
    /// A change set holds more than one transaction for this document.
    case duplicateTransaction(URL)
    /// The transaction was computed against `expected`, but the document is at `current`.
    case staleRevision(URL, expected: SourceRevision, current: SourceRevision)
    /// The replacements for this document are invalid.
    case invalidEdit(URL, TextEditError)
    /// The selection isn't on character boundaries inside the text.
    case invalidSelection(Selection)
    /// A view needs at least one selection.
    case noSelection
    /// The action to undo or redo also changed this document, which has changed since.
    case undoBlocked(URL)
}
