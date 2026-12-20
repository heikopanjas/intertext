import IntertextCore
import IntertextIndex

/// A resolved transclusion: what a ``IntertextCore/TransclusionBlock`` points at, and how to show it.
public struct Transclusion: Sendable, Equatable {
    public var target: LinkTarget
    /// `nil` lets the style engine decide.
    public var displayMode: TransclusionDisplayMode?
    public var selection: TransclusionSelection
    public var citation: CitationStyle?
    public var span: SourceSpan?

    public init(
        target: LinkTarget,
        displayMode: TransclusionDisplayMode? = nil,
        selection: TransclusionSelection = TransclusionSelection(),
        citation: CitationStyle? = nil,
        span: SourceSpan? = nil
    ) {
        self.target = target
        self.displayMode = displayMode
        self.selection = selection
        self.citation = citation
        self.span = span
    }
}
