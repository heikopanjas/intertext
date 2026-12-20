import IntertextCore

/// One or more consecutive blank (whitespace-only) physical lines, kept as trivia so the
/// tree stays lossless.
public struct MarkdownBlankLines: Sendable, Equatable {
    public var lineCount: Int
    public var span: SourceSpan

    public init(lineCount: Int, span: SourceSpan) {
        self.lineCount = lineCount
        self.span = span
    }

    public var fullSpan: SourceSpan {
        return self.span
    }
}
