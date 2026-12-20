/// How a block's lines align. `natural` follows the writing direction; `justified` stretches
/// every line but the last to both edges.
public enum TextAlignment: Sendable, Equatable {
    case natural
    case justified
}
