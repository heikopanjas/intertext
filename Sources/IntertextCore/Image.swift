import Foundation

/// A normalized image reference.
public struct Image: Sendable, Equatable {
    public var source: URL?
    public var rawSource: String
    public var altText: [Inline]
    public var span: SourceSpan?

    public init(source: URL? = nil, rawSource: String, altText: [Inline], span: SourceSpan? = nil) {
        self.source = source
        self.rawSource = rawSource
        self.altText = altText
        self.span = span
    }
}
