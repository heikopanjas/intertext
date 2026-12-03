/// How much undo history a session keeps. When either limit is exceeded, the oldest actions
/// are dropped, in every document. The newest action is always kept.
public struct HistoryLimit: Sendable, Equatable {
    /// The most actions kept across all documents.
    public var actions: Int
    /// The most text, in UTF-8 bytes, kept across all actions: both inserted and removed text
    /// count.
    public var bytes: Int

    public init(actions: Int = 1000, bytes: Int = 16 << 20) {
        self.actions = actions
        self.bytes = bytes
    }
}
