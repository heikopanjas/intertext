import IntertextCore

/// A `#+BEGIN_SRC` / `#+END_SRC` block.
public struct OrgSourceBlock: Sendable, Equatable {
    /// Verbatim text after `#+BEGIN_SRC`, e.g. `"swift :results none"`. Empty when absent.
    public var headerArguments: String
    public var headerArgumentsSpan: SourceSpan?
    /// Body text exactly as it appears in source, excluding `#+BEGIN_SRC`/`#+END_SRC` themselves.
    public var body: String
    public var bodySpan: SourceSpan?
    /// Leading space count on the opening `#+BEGIN_SRC` line.
    public var indentation: Int
    public var beginSpan: SourceSpan
    /// `nil` when the block is unterminated at end of input.
    public var endSpan: SourceSpan?
    public var span: SourceSpan
    public var fullSpan: SourceSpan

    public init(
        headerArguments: String,
        headerArgumentsSpan: SourceSpan?,
        body: String,
        bodySpan: SourceSpan?,
        indentation: Int,
        beginSpan: SourceSpan,
        endSpan: SourceSpan?,
        span: SourceSpan,
        fullSpan: SourceSpan
    ) {
        self.headerArguments = headerArguments
        self.headerArgumentsSpan = headerArgumentsSpan
        self.body = body
        self.bodySpan = bodySpan
        self.indentation = indentation
        self.beginSpan = beginSpan
        self.endSpan = endSpan
        self.span = span
        self.fullSpan = fullSpan
    }

    /// First whitespace-delimited token of `headerArguments`.
    public var language: String? {
        return self.headerArguments.split(separator: " ").first.map(String.init)
    }

    /// `body` with up to `indentation` leading spaces removed from each physical line,
    /// each line's own terminator preserved.
    public var strippedBody: String {
        return self.body.strippingLeadingSpaces(upTo: self.indentation)
    }
}
