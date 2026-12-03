/// The source of one normalized `Inline`, mirroring its structure like `StyledInline` does.
///
/// Text, inline code, and raw inlines have ``text`` origins that tile their text. Emphasis,
/// strong, underline, and strikethrough have one ``children`` entry per contained inline; a
/// link mirrors its label and an image its alt text.
public struct InlineOrigin: Sendable, Equatable {
    /// The whole inline in the source, delimiters included.
    public var span: SourceSpan?
    public var text: [TextOrigin]
    public var children: [InlineOrigin]

    public init(span: SourceSpan? = nil, text: [TextOrigin] = [], children: [InlineOrigin] = []) {
        self.span = span
        self.text = text
        self.children = children
    }
}
