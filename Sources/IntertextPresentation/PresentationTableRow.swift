/// One row of a table's presentation block, which corresponds to one line of its source.
///
/// It holds no source positions, so a table that an edit elsewhere only moved stays equal.
public enum PresentationTableRow: Sendable, Hashable {
    /// A horizontal line.
    case rule
    /// How many of the block's runs belong to each cell, in order. An empty cell has none.
    case cells(runCounts: [Int])
}
