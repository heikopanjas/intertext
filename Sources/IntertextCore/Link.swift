import Foundation

/// A normalized inline link.
public struct Link: Sendable, Equatable {
    public var destination: URL?
    public var rawDestination: String
    public var label: [Inline]
    /// An optional link title, e.g. the `"c"` in Markdown `[a](b "c")`. `nil` when absent
    /// or not applicable to the source format.
    public var title: String?
    /// The parsed destination. `Normalizer` always sets it; `nil` only for hand-built links.
    public var address: LinkAddress?
    public var span: SourceSpan?
    /// Only the destination's bytes, which a link rewrite replaces.
    public var destinationSpan: SourceSpan?

    public init(
        destination: URL? = nil,
        rawDestination: String,
        label: [Inline],
        title: String? = nil,
        address: LinkAddress? = nil,
        span: SourceSpan? = nil,
        destinationSpan: SourceSpan? = nil
    ) {
        self.destination = destination
        self.rawDestination = rawDestination
        self.label = label
        self.title = title
        self.address = address
        self.span = span
        self.destinationSpan = destinationSpan
    }
}
