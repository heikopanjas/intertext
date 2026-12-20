import IntertextCore

/// A `intertext-id:` marker comment, such as `// intertext-id: 3f2a…`, that gives a source code file
/// its document ID.
public struct IDMarker: Sendable, Equatable {
    /// The ID as written, without surrounding spaces; it may still be unusable.
    public var value: String
    /// Where `value` is; empty after `intertext-id:` when the value is missing.
    public var valueSpan: SourceSpan
    /// The marker line's text, without its terminator.
    public var span: SourceSpan

    public init(value: String, valueSpan: SourceSpan, span: SourceSpan) {
        self.value = value
        self.valueSpan = valueSpan
        self.span = span
    }
}
