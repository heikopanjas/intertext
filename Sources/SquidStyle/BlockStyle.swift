/// A complete, resolved set of layout values for one block.
///
/// Block properties don't inherit: a block's style comes from the rule matching that block,
/// applied to the zero defaults of `BlockStyle()`.
public struct BlockStyle: Sendable, Equatable {
    public var marginBefore: Double
    public var marginAfter: Double
    public var indent: Double

    public init(marginBefore: Double = 0.0, marginAfter: Double = 0.0, indent: Double = 0.0) {
        self.marginBefore = marginBefore
        self.marginAfter = marginAfter
        self.indent = indent
    }
}
