import IntertextCore

/// A `<!-- transclude options -->` comment, which turns the link before it into a
/// transclusion.
public struct MarkdownTransclusionMarker: Sendable, Equatable {
    /// The words after `transclude`, without surrounding spaces, such as `excerpt 200`. Empty
    /// when absent.
    public var options: String
    public var optionsSpan: SourceSpan?
    /// The comment verbatim, from `<!--` through `-->`.
    public var text: String
    public var span: SourceSpan

    public init(options: String, optionsSpan: SourceSpan?, text: String, span: SourceSpan) {
        self.options = options
        self.optionsSpan = optionsSpan
        self.text = text
        self.span = span
    }
}
