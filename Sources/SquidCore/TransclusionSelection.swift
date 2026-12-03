/// Which part of a transclusion target's content to show.
public struct TransclusionSelection: Sendable, Equatable {
    /// org-transclusion's `:only-contents`: drop the target heading's own line.
    public var omitsHeadingLine: Bool
    /// 1-based lines of the content that remain after `omitsHeadingLine`.
    public var lines: ClosedRange<Int>?

    public init(omitsHeadingLine: Bool = false, lines: ClosedRange<Int>? = nil) {
        self.omitsHeadingLine = omitsHeadingLine
        self.lines = lines
    }
}
