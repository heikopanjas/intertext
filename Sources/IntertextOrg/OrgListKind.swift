/// A list's marker category, including the source-specific character(s) used
/// — one value covers a whole `OrgList`, since a change of character always
/// starts a new list rather than continuing the current one.
public enum OrgListKind: Sendable, Equatable {
    case unordered(marker: Character)
    /// `start` is the number the list's first item was written with, e.g. 5
    /// for a list whose first item is `5. item`. Later items' own literal
    /// numbers are not separately stored — round-trip fidelity comes from
    /// spans alone, not from any stored field.
    case ordered(delimiter: Character, start: Int)
}
