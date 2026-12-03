/// The resolved text style for one `Inline`, mirroring its structure.
///
/// Emphasis, strong, underline, and strikethrough have one ``children`` entry per contained
/// inline; a link mirrors its label and an image its alt text. Every other inline has none.
public struct StyledInline: Sendable, Equatable {
    public var textStyle: TextStyle
    public var children: [StyledInline]

    public init(textStyle: TextStyle, children: [StyledInline] = []) {
        self.textStyle = textStyle
        self.children = children
    }
}
