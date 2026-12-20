import IntertextCore

/// A `#+TRANSCLUDE: [[link]] :options` line, the org-transclusion package's syntax.
public struct OrgTransclusion: Sendable, Equatable {
    /// The link at the start of the value; `nil` when the value doesn't start with one.
    public var link: OrgLink?
    /// The text after the link, without surrounding spaces, such as
    /// `:only-contents :lines 3-5`. Empty when absent.
    public var options: String
    public var optionsSpan: SourceSpan?
    /// Verbatim line content, excluding its terminator.
    public var text: String
    public var span: SourceSpan
    public var fullSpan: SourceSpan

    public init(link: OrgLink?, options: String, optionsSpan: SourceSpan?, text: String, span: SourceSpan, fullSpan: SourceSpan) {
        self.link = link
        self.options = options
        self.optionsSpan = optionsSpan
        self.text = text
        self.span = span
        self.fullSpan = fullSpan
    }
}
