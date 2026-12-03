/// A logical caret movement. Movements that depend on layout, such as up and down or page
/// down, belong to the frontend: it resolves them to offsets and selects them.
public enum Movement: Sendable, Hashable {
    /// To the previous grapheme-cluster boundary.
    case characterBackward
    /// To the next grapheme-cluster boundary.
    case characterForward
    /// To the start of the line.
    case lineStart
    /// To the end of the line's content, before its terminator.
    case lineEnd
    /// To the start of the document.
    case documentStart
    /// To the end of the document.
    case documentEnd
}
