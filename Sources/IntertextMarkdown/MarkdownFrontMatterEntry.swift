import IntertextCore

/// One top-level `key: value` entry of YAML front matter.
public struct MarkdownFrontMatterEntry: Sendable, Equatable {
    /// The key as written.
    public var key: String
    /// The value, unquoted, when it is a flat scalar: plain, double-quoted (escapes `\"` and
    /// `\\` only), or single-quoted. `nil` for anything else: no value, a nested map or list, a
    /// flow collection, an anchor, alias, tag, or block scalar, or a value continued on
    /// indented lines.
    public var value: String?
    public var keySpan: SourceSpan
    /// The value as written on the key line, quotes and trailing comment included. `nil` when
    /// nothing follows the colon.
    public var valueSpan: SourceSpan?
    /// The key line and any indented continuation lines.
    public var span: SourceSpan

    public init(key: String, value: String?, keySpan: SourceSpan, valueSpan: SourceSpan?, span: SourceSpan) {
        self.key = key
        self.value = value
        self.keySpan = keySpan
        self.valueSpan = valueSpan
        self.span = span
    }
}
