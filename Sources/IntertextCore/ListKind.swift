/// The source-independent list marker category.
public enum ListKind: Sendable, Equatable {
    /// `start` is the number the list's first item was written with, e.g. 5
    /// for a list whose first item is `5. item`.
    case ordered(start: Int)
    case unordered
}
