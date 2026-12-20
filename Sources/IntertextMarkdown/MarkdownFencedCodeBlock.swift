import IntertextCore

/// A fenced code block delimited by matching runs of backticks or tildes.
public struct MarkdownFencedCodeBlock: Sendable, Equatable {
    /// `` ` `` or `~`.
    public var fenceCharacter: Character
    public var fenceLength: Int
    /// Leading space count on the opening fence line; 0...3.
    public var indentation: Int
    /// Verbatim text following the opening fence. Empty when absent.
    public var infoString: String
    public var infoStringSpan: SourceSpan?
    /// Verbatim body.
    public var body: String
    public var bodySpan: SourceSpan?
    /// The whole opening line: fence characters plus info string.
    public var openingFenceSpan: SourceSpan
    /// `nil` when the block is unterminated at end of input.
    public var closingFenceSpan: SourceSpan?
    public var span: SourceSpan
    public var fullSpan: SourceSpan

    public init(
        fenceCharacter: Character,
        fenceLength: Int,
        indentation: Int,
        infoString: String,
        infoStringSpan: SourceSpan?,
        body: String,
        bodySpan: SourceSpan?,
        openingFenceSpan: SourceSpan,
        closingFenceSpan: SourceSpan?,
        span: SourceSpan,
        fullSpan: SourceSpan
    ) {
        self.fenceCharacter = fenceCharacter
        self.fenceLength = fenceLength
        self.indentation = indentation
        self.infoString = infoString
        self.infoStringSpan = infoStringSpan
        self.body = body
        self.bodySpan = bodySpan
        self.openingFenceSpan = openingFenceSpan
        self.closingFenceSpan = closingFenceSpan
        self.span = span
        self.fullSpan = fullSpan
    }

    /// First whitespace-delimited token of `infoString`.
    public var language: String? {
        return self.infoString.split(separator: " ").first.map(String.init)
    }

    /// `body` with up to `indentation` leading spaces removed from each physical line,
    /// each line's own terminator preserved — the CommonMark fence de-indentation rule.
    public var strippedBody: String {
        return self.body.strippingLeadingSpaces(upTo: self.indentation)
    }
}
