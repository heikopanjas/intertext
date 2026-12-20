import IntertextCore

/// One `:NAME: value` line inside a property drawer.
public struct OrgProperty: Sendable, Equatable {
    /// The name as written, without the surrounding colons, e.g. `ID` or `CUSTOM_ID`.
    public var name: String
    /// The text after the name, without surrounding spaces. Empty when absent.
    public var value: String
    public var nameSpan: SourceSpan
    /// `nil` when `value` is empty.
    public var valueSpan: SourceSpan?
    /// Line content only.
    public var span: SourceSpan

    public init(name: String, value: String, nameSpan: SourceSpan, valueSpan: SourceSpan?, span: SourceSpan) {
        self.name = name
        self.value = value
        self.nameSpan = nameSpan
        self.valueSpan = valueSpan
        self.span = span
    }
}
