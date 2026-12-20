import IntertextCore
import IntertextIndex

/// One transclusion, expanded: the content it shows, parsed in the target's format.
///
/// Content is always live: it comes from the target's current source every time and is never
/// stored. It is read-only; editing it means editing the target.
public struct TransclusionExpansion: Sendable, Equatable {
    public var target: LinkTarget
    public var status: TransclusionStatus
    public var displayMode: TransclusionDisplayMode
    /// The selected content. Empty unless `status` is `.expanded`. Spans inside are relative to
    /// the selected text, not to the target file.
    public var blocks: [Block]
    /// One expansion per transclusion block in `blocks`, depth-first in document order.
    public var nested: [TransclusionExpansion]
    /// Warnings for a cycle, the depth limit, or an external URL.
    public var diagnostics: [Diagnostic]

    public init(
        target: LinkTarget,
        status: TransclusionStatus,
        displayMode: TransclusionDisplayMode,
        blocks: [Block] = [],
        nested: [TransclusionExpansion] = [],
        diagnostics: [Diagnostic] = []
    ) {
        self.target = target
        self.status = status
        self.displayMode = displayMode
        self.blocks = blocks
        self.nested = nested
        self.diagnostics = diagnostics
    }
}
