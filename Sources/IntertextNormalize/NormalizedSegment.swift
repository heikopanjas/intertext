import IntertextCore

/// A run of top-level nodes normalized on its own: nothing outside it changes its result,
/// except the lines its parse read ahead.
///
/// Attached state never crosses a segment boundary: a Markdown ID line and an org
/// `#+NAME:` or `#+ATTR_INTERTEXT:` line stay in the segment of the block they annotate.
package struct NormalizedSegment: Sendable {
    package var start: SourceLocation
    /// The end of the segment's last line, terminator included.
    package var end: SourceLocation
    /// The end of the furthest line its parse read; `nil` when it read to the end of the
    /// input.
    package var dependencyEnd: SourceLocation?
    /// `true` when its last node still waits for the block it annotates, which only happens
    /// at the end of the input.
    package var carriesState: Bool
    /// `true` when it has a node other than blank lines.
    package var hasContent: Bool
    /// `true` when it holds a node that sets the document's ID or metadata: Markdown front
    /// matter, an org file-level drawer, or an org keyword other than an affiliated one.
    package var isHeader: Bool
    /// The segment's blocks, origins, and diagnostics; for a header segment also the ID and
    /// metadata it sets.
    package var result: NormalizationResult

    package init(
        start: SourceLocation,
        end: SourceLocation,
        dependencyEnd: SourceLocation?,
        carriesState: Bool,
        hasContent: Bool,
        isHeader: Bool,
        result: NormalizationResult
    ) {
        self.start = start
        self.end = end
        self.dependencyEnd = dependencyEnd
        self.carriesState = carriesState
        self.hasContent = hasContent
        self.isHeader = isHeader
        self.result = result
    }
}
