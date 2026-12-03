/// A command performed in a view. Key bindings and input handling stay in the frontend,
/// which turns events into commands; replaying the same commands gives the same text and
/// history.
public enum EditCommand: Sendable, Hashable {
    /// Typing: replaces every selection with the text. Consecutive typing in one view undoes
    /// as one action.
    case type(String)
    /// Replaces every selection with the text as one action of its own, as for a paste.
    case insert(String)
    /// Replaces every selection with the document's line terminator.
    case insertLineBreak
    /// Deletes every selection, or the character before each caret. Consecutive deletions
    /// in one view undo as one action.
    case deleteBackward
    /// Deletes every selection, or the character after each caret.
    case deleteForward
    /// Replaces the view's selections. Each end must be a character boundary.
    case select([Selection])
    /// Selects the whole document.
    case selectAll
    /// Moves every caret, or with `extending` every selection's head.
    case move(Movement, extending: Bool)
    /// Replaces the text being composed, or every selection when composition starts. The
    /// composed text is part of the source at once; the frontend shows it as marked text.
    case setComposition(String)
    /// Keeps the composed text. The composition undoes as one action.
    case commitComposition
    /// Removes the composed text and restores the text and selections from before the
    /// composition started. Leaves no history.
    case cancelComposition
    /// Ends the current typing or deletion group, so the next one undoes separately.
    case endUndoGroup
    /// Undoes the last action in the view's document.
    case undo
    /// Redoes the last undone action in the view's document.
    case redo
}
