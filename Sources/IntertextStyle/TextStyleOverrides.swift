/// The typography properties a style rule sets. `nil` leaves a property to the enclosing
/// style, so a rule that changes only the weight keeps the inherited family and size.
public struct TextStyleOverrides: Sendable, Equatable {
    public var fontFamily: String?
    public var fontSize: Double?
    public var fontWeight: FontWeight?
    public var lineHeight: LineHeight?
    public var tracking: Double?
    public var numberStyle: NumberStyle?
    public var ligatures: Bool?

    public init(
        fontFamily: String? = nil,
        fontSize: Double? = nil,
        fontWeight: FontWeight? = nil,
        lineHeight: LineHeight? = nil,
        tracking: Double? = nil,
        numberStyle: NumberStyle? = nil,
        ligatures: Bool? = nil
    ) {
        self.fontFamily = fontFamily
        self.fontSize = fontSize
        self.fontWeight = fontWeight
        self.lineHeight = lineHeight
        self.tracking = tracking
        self.numberStyle = numberStyle
        self.ligatures = ligatures
    }

    /// Returns `base` with every property this value sets replaced.
    /// - Parameter base: The inherited style.
    /// - Returns: The complete style after applying these overrides.
    public func applied(to base: TextStyle) -> TextStyle {
        return TextStyle(
            fontFamily: self.fontFamily ?? base.fontFamily,
            fontSize: self.fontSize ?? base.fontSize,
            fontWeight: self.fontWeight ?? base.fontWeight,
            lineHeight: self.lineHeight ?? base.lineHeight,
            tracking: self.tracking ?? base.tracking,
            numberStyle: self.numberStyle ?? base.numberStyle,
            ligatures: self.ligatures ?? base.ligatures
        )
    }

    /// Combines two overrides for the same selector; `later` wins for every property it sets.
    /// - Parameter later: Overrides declared after this one.
    /// - Returns: The combined overrides.
    public func merging(_ later: TextStyleOverrides) -> TextStyleOverrides {
        return TextStyleOverrides(
            fontFamily: later.fontFamily ?? self.fontFamily,
            fontSize: later.fontSize ?? self.fontSize,
            fontWeight: later.fontWeight ?? self.fontWeight,
            lineHeight: later.lineHeight ?? self.lineHeight,
            tracking: later.tracking ?? self.tracking,
            numberStyle: later.numberStyle ?? self.numberStyle,
            ligatures: later.ligatures ?? self.ligatures
        )
    }
}
