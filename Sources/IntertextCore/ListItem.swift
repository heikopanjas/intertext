/// A normalized list item containing nested blocks.
public struct ListItem: Sendable, Equatable {
    public var blocks: [Block]
    /// The item's stable fragment ID, from a Markdown `<!-- id: … -->` in the item's own
    /// text. org list items can't carry one. `nil` when absent or unusable.
    public var id: String?
    /// The item's checkbox, right after its marker; `nil` when it has none.
    public var checkbox: CheckboxState?
    /// The checkbox's three bytes, such as `[ ]`, which are not part of the item's text.
    public var checkboxSpan: SourceSpan?
    /// org's statistics cookie on the item's first line, which is not part of the item's
    /// text; `nil` when absent.
    public var progress: ProgressCookie?
    public var span: SourceSpan?

    public init(
        blocks: [Block],
        id: String? = nil,
        checkbox: CheckboxState? = nil,
        checkboxSpan: SourceSpan? = nil,
        progress: ProgressCookie? = nil,
        span: SourceSpan? = nil
    ) {
        self.blocks = blocks
        self.id = id
        self.checkbox = checkbox
        self.checkboxSpan = checkboxSpan
        self.progress = progress
        self.span = span
    }
}
