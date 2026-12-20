import IntertextCore

/// A structure that encloses a presentation block, from which a frontend draws list markers,
/// quote bars, and transclusion frames.
public enum PresentationContainer: Sendable, Equatable {
    /// An item of a list; `index` counts from zero. Only the item's first block shows the
    /// marker.
    case listItem(kind: ListKind, index: Int, isFirstBlock: Bool)
    /// A block quote.
    case quote
    /// Content transcluded from another place: generated and read-only.
    case transclusion
}
