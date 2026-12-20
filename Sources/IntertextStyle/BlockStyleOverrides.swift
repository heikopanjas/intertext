import IntertextCore

/// The layout properties a style rule sets for a block. `nil` leaves a property at its
/// default; block properties never inherit from enclosing blocks.
public struct BlockStyleOverrides: Sendable, Equatable {
    public var marginBefore: Double?
    public var marginAfter: Double?
    public var indent: Double?
    public var transclusionDisplay: TransclusionDisplayMode?
    public var alignment: TextAlignment?
    public var hyphenation: Bool?

    public init(
        marginBefore: Double? = nil,
        marginAfter: Double? = nil,
        indent: Double? = nil,
        transclusionDisplay: TransclusionDisplayMode? = nil,
        alignment: TextAlignment? = nil,
        hyphenation: Bool? = nil
    ) {
        self.marginBefore = marginBefore
        self.marginAfter = marginAfter
        self.indent = indent
        self.transclusionDisplay = transclusionDisplay
        self.alignment = alignment
        self.hyphenation = hyphenation
    }

    /// Returns `base` with every property this value sets replaced.
    /// - Parameter base: The default block style.
    /// - Returns: The complete style after applying these overrides.
    public func applied(to base: BlockStyle) -> BlockStyle {
        return BlockStyle(
            marginBefore: self.marginBefore ?? base.marginBefore,
            marginAfter: self.marginAfter ?? base.marginAfter,
            indent: self.indent ?? base.indent,
            transclusionDisplay: self.transclusionDisplay ?? base.transclusionDisplay,
            alignment: self.alignment ?? base.alignment,
            hyphenation: self.hyphenation ?? base.hyphenation
        )
    }

    /// Combines two overrides for the same selector; `later` wins for every property it sets.
    /// - Parameter later: Overrides declared after this one.
    /// - Returns: The combined overrides.
    public func merging(_ later: BlockStyleOverrides) -> BlockStyleOverrides {
        return BlockStyleOverrides(
            marginBefore: later.marginBefore ?? self.marginBefore,
            marginAfter: later.marginAfter ?? self.marginAfter,
            indent: later.indent ?? self.indent,
            transclusionDisplay: later.transclusionDisplay ?? self.transclusionDisplay,
            alignment: later.alignment ?? self.alignment,
            hyphenation: later.hyphenation ?? self.hyphenation
        )
    }
}
