/// A transclusion in a document: a link whose target's content is shown in place.
///
/// org writes `#+TRANSCLUDE: [[link]] :options`; Markdown writes a paragraph holding one link
/// followed by `<!-- transclude options -->`.
public struct TransclusionBlock: Sendable, Equatable {
    public var link: Link
    /// The display mode written in the source; `nil` lets the style engine decide.
    public var displayMode: TransclusionDisplayMode?
    public var selection: TransclusionSelection
    public var span: SourceSpan?

    public init(link: Link, displayMode: TransclusionDisplayMode? = nil, selection: TransclusionSelection = TransclusionSelection(), span: SourceSpan? = nil) {
        self.link = link
        self.displayMode = displayMode
        self.selection = selection
        self.span = span
    }
}
