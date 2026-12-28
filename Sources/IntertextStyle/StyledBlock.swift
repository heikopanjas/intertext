/// The resolved styles for one `Block`, mirroring its structure.
///
/// - A heading or paragraph has one ``inlines`` entry per inline of its title or content.
/// - A list has one ``children`` entry per list item; each item's ``children`` mirror the
///   item's blocks.
/// - A block quote has one ``children`` entry per contained block.
/// - A table has one ``children`` entry per row; each row's ``children`` have one entry per cell, with one ``inlines``
///   entry per inline.
/// - Every other block has neither.
public struct StyledBlock: Sendable, Equatable {
    public var textStyle: TextStyle
    public var blockStyle: BlockStyle
    public var children: [StyledBlock]
    public var inlines: [StyledInline]

    public init(textStyle: TextStyle, blockStyle: BlockStyle, children: [StyledBlock] = [], inlines: [StyledInline] = []) {
        self.textStyle = textStyle
        self.blockStyle = blockStyle
        self.children = children
        self.inlines = inlines
    }
}
