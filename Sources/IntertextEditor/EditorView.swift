import Foundation

/// One view's logical state over a document: its selections and, while an input method is
/// composing, the ranges of the uncommitted text. Several views can show one document, each
/// with its own selections. Scrolling, layout, and geometry belong to the frontend.
public struct EditorView: Sendable, Equatable {
    /// The URI of the document the view shows.
    public let document: URL
    /// The selections in text order, never overlapping. Every view has at least one.
    public internal(set) var selections: [Selection]
    /// The ranges of the text an input method is still composing, one per selection. Empty
    /// when the view isn't composing.
    public internal(set) var markedRanges: [Range<Int>]

    init(document: URL) {
        self.document = document
        self.selections = [Selection.caret(0)]
        self.markedRanges = []
    }
}
