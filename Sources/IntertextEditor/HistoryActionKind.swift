/// What made a history action, which decides whether the next change merges into it.
enum HistoryActionKind: Sendable, Equatable {
    case typing
    case deletion
    case composition
    case single
}
