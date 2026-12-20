/// A complete, resolved set of typography values for a piece of text.
///
/// Themes don't set `TextStyle` directly; they set ``TextStyleOverrides``, and resolution
/// fills every property, starting from ``builtInDefault``. Paragraph spacing, alignment, and
/// hyphenation are block properties and live in ``BlockStyle``.
///
/// `italic`, `underline`, and `strikethrough` are off unless a rule turns them on, usually for
/// `.emphasis`, `.underline`, and `.strikethrough`; like every text property they inherit, so
/// nested emphasis keeps them.
///
/// Three family names are reserved for the platform's system designs, which frontends map to
/// their own fonts: `System`, the default sans-serif design; `System Serif`; and `System Mono`.
/// Every other name is a font family as installed.
public struct TextStyle: Sendable, Equatable {
    /// The values every resolution starts from, before any rule applies.
    public static let builtInDefault = TextStyle(fontFamily: "System", fontSize: 16)

    public var fontFamily: String
    public var fontSize: Double
    public var fontWeight: FontWeight
    public var lineHeight: LineHeight
    public var tracking: Double
    /// Lining or old-style figures.
    public var numberStyle: NumberStyle
    /// Whether the font's standard ligatures, such as fi and fl, are used.
    public var ligatures: Bool
    /// Whether the text is set in the italic of its family.
    public var italic: Bool
    /// Whether the text is underlined.
    public var underline: Bool
    /// Whether the text is struck through.
    public var strikethrough: Bool

    public init(
        fontFamily: String,
        fontSize: Double,
        fontWeight: FontWeight = .regular,
        lineHeight: LineHeight = .multiple(1.0),
        tracking: Double = 0.0,
        numberStyle: NumberStyle = .lining,
        ligatures: Bool = true,
        italic: Bool = false,
        underline: Bool = false,
        strikethrough: Bool = false
    ) {
        self.fontFamily = fontFamily
        self.fontSize = fontSize
        self.fontWeight = fontWeight
        self.lineHeight = lineHeight
        self.tracking = tracking
        self.numberStyle = numberStyle
        self.ligatures = ligatures
        self.italic = italic
        self.underline = underline
        self.strikethrough = strikethrough
    }
}
