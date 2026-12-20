import IntertextCore

/// A `#+KEY: value` line, such as `#+TITLE: Notes` or `#+NAME: style-rules`.
public struct OrgKeyword: Sendable, Equatable {
    /// The keys org treats as affiliated: they describe the element that follows them.
    /// Keys starting with `ATTR_` are affiliated too. Compared case-insensitively.
    public static let affiliatedKeys: Set<String> = ["NAME", "CAPTION", "HEADER", "PLOT", "RESULTS"]

    /// The key as written, without `#+` and the colon.
    public var key: String
    /// The text after the colon, without surrounding spaces. Empty when absent.
    public var value: String
    /// `true` when this is an affiliated keyword directly followed by the element it
    /// describes (a paragraph, list, or source block), with only other affiliated keywords
    /// between them.
    public var isAttachedToNextElement: Bool
    public var keySpan: SourceSpan
    /// `nil` when `value` is empty.
    public var valueSpan: SourceSpan?
    /// Line content only.
    public var span: SourceSpan
    /// Line content plus its terminator.
    public var fullSpan: SourceSpan

    public init(
        key: String,
        value: String,
        isAttachedToNextElement: Bool = false,
        keySpan: SourceSpan,
        valueSpan: SourceSpan?,
        span: SourceSpan,
        fullSpan: SourceSpan
    ) {
        self.key = key
        self.value = value
        self.isAttachedToNextElement = isAttachedToNextElement
        self.keySpan = keySpan
        self.valueSpan = valueSpan
        self.span = span
        self.fullSpan = fullSpan
    }

    /// Whether `key` names an affiliated keyword: one of ``affiliatedKeys`` or `ATTR_…`.
    /// - Parameter key: A keyword key as written.
    /// - Returns: `true` for affiliated keys, in any letter case.
    public static func isAffiliated(key: String) -> Bool {
        let uppercased = key.uppercased()
        return Self.affiliatedKeys.contains(uppercased) == true || uppercased.hasPrefix("ATTR_") == true
    }
}
