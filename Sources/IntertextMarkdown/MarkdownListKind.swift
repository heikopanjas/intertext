/// A list's marker category, including the source-specific character(s)
/// used — one value covers a whole `MarkdownList`, since a change of
/// character always starts a new list rather than continuing the current
/// one.
public enum MarkdownListKind: Sendable, Equatable {
    /// `-`, `+`, or `*`.
    case unordered(marker: Character)
    /// `start` is the number the list's first item was written with, e.g. 5
    /// for a list whose first item is `5. item`. Later items' own literal
    /// numbers are not separately stored — round-trip fidelity comes from
    /// spans alone, not from any stored field. Delimiter is `.` or `)`.
    case ordered(delimiter: Character, start: Int)
}
