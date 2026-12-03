/// A style rule: the typography and layout properties it sets for every element its
/// selector matches. Properties left `nil` come from the enclosing style or the defaults.
public struct StyleRule: Sendable, Equatable {
    public var selector: StyleSelector
    public var textStyle: TextStyleOverrides
    public var blockStyle: BlockStyleOverrides

    public init(selector: StyleSelector, textStyle: TextStyleOverrides = TextStyleOverrides(), blockStyle: BlockStyleOverrides = BlockStyleOverrides()) {
        self.selector = selector
        self.textStyle = textStyle
        self.blockStyle = blockStyle
    }
}
