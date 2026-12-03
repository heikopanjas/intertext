/// A complete, resolved set of typography values for a piece of text.
///
/// Themes don't set `TextStyle` directly; they set ``TextStyleOverrides``, and resolution
/// fills every property, starting from ``builtInDefault``. Paragraph spacing is a block
/// property and lives in ``BlockStyle``.
public struct TextStyle: Sendable, Equatable {
    /// The values every resolution starts from, before any rule applies.
    public static let builtInDefault = TextStyle(fontFamily: "System", fontSize: 16)

    public var fontFamily: String
    public var fontSize: Double
    public var fontWeight: FontWeight
    public var lineHeight: LineHeight
    public var tracking: Double

    public init(
        fontFamily: String,
        fontSize: Double,
        fontWeight: FontWeight = .regular,
        lineHeight: LineHeight = .multiple(1.0),
        tracking: Double = 0.0
    ) {
        self.fontFamily = fontFamily
        self.fontSize = fontSize
        self.fontWeight = fontWeight
        self.lineHeight = lineHeight
        self.tracking = tracking
    }
}
