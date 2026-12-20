import IntertextCore

/// A complete, resolved set of layout values for one block.
///
/// Block properties don't inherit: a block's style comes from the rule matching that block,
/// applied to the defaults of `BlockStyle()`.
public struct BlockStyle: Sendable, Equatable {
    public var marginBefore: Double
    public var marginAfter: Double
    public var indent: Double
    /// How a transclusion shows its content; only meaningful for transclusion blocks. A display
    /// mode written in the source overrides the rule's.
    public var transclusionDisplay: TransclusionDisplayMode
    /// How the block's lines align.
    public var alignment: TextAlignment
    /// Whether words may break across lines, in the language of the text.
    public var hyphenation: Bool

    public init(
        marginBefore: Double = 0.0,
        marginAfter: Double = 0.0,
        indent: Double = 0.0,
        transclusionDisplay: TransclusionDisplayMode = .full,
        alignment: TextAlignment = .natural,
        hyphenation: Bool = false
    ) {
        self.marginBefore = marginBefore
        self.marginAfter = marginAfter
        self.indent = indent
        self.transclusionDisplay = transclusionDisplay
        self.alignment = alignment
        self.hyphenation = hyphenation
    }
}
