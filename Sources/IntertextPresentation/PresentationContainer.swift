import IntertextCore

/// A structure that encloses a presentation block, from which a frontend draws list markers,
/// quote bars, and transclusion frames.
public enum PresentationContainer: Sendable, Equatable {
    /// An item of a list; `index` counts from zero. Only the item's first block shows the
    /// marker and the checkbox, whose bytes are hidden from the text like other markup.
    case listItem(kind: ListKind, index: Int, isFirstBlock: Bool, checkbox: CheckboxState?)
    /// A block quote.
    case quote
    /// Content transcluded from another place: generated and read-only.
    case transclusion
}
