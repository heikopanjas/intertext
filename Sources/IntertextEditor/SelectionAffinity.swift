/// Which way a caret goes when text is inserted exactly at its offset by someone else: by
/// another view, a change set, or undo.
public enum SelectionAffinity: Sendable, Hashable {
    /// The caret stays before the inserted text.
    case before
    /// The caret moves after the inserted text.
    case after
}
