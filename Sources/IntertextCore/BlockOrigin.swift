/// The source of one normalized `Block`, mirroring its structure like `StyledBlock` does.
///
/// - A heading or paragraph has one ``inlines`` entry per inline of its title or content; a
///   transclusion one per inline of its link label.
/// - A list has one ``children`` entry per item; each item's ``children`` mirror its blocks.
/// - A block quote has one ``children`` entry per contained block.
/// - A table has one ``children`` entry per row; each row's ``children`` have one entry per cell, with one ``inlines``
///   entry per inline.
/// - A code block or raw block has ``text`` origins that tile its text.
public struct BlockOrigin: Sendable, Equatable {
    public var span: SourceSpan?
    public var text: [TextOrigin]
    public var inlines: [InlineOrigin]
    public var children: [BlockOrigin]

    public init(span: SourceSpan? = nil, text: [TextOrigin] = [], inlines: [InlineOrigin] = [], children: [BlockOrigin] = []) {
        self.span = span
        self.text = text
        self.inlines = inlines
        self.children = children
    }
}
