/// A source-specific block retained when no normalized equivalent exists yet.
public struct RawBlock: Sendable, Equatable {
    public var format: SourceFormat
    public var text: String
    public var span: SourceSpan?

    public init(format: SourceFormat, text: String, span: SourceSpan? = nil) {
        self.format = format
        self.text = text
        self.span = span
    }
}
