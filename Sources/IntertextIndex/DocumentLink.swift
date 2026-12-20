import IntertextCore

/// A structural link found in an indexed file, with its current resolution.
public struct DocumentLink: Sendable, Equatable {
    public var source: FileKey
    /// How the link was written, kept so rename and move can rewrite it.
    public var address: LinkAddress
    /// The destination exactly as written, which a rewrite keeps prefixes and anchors of.
    public var rawDestination: String
    public var target: LinkTarget
    public var kind: LinkKind
    /// The label's plain text; `nil` when the link has none.
    public var label: String?
    /// The whole link.
    public var span: SourceSpan?
    /// Only the destination's bytes, which a rewrite replaces.
    public var destinationSpan: SourceSpan
    /// The matched heading or block, for `.section` and `.anchor` targets.
    public var targetSpan: SourceSpan?

    public init(
        source: FileKey,
        address: LinkAddress,
        rawDestination: String,
        target: LinkTarget,
        kind: LinkKind = .link,
        label: String? = nil,
        span: SourceSpan? = nil,
        destinationSpan: SourceSpan,
        targetSpan: SourceSpan? = nil
    ) {
        self.source = source
        self.address = address
        self.rawDestination = rawDestination
        self.target = target
        self.kind = kind
        self.label = label
        self.span = span
        self.destinationSpan = destinationSpan
        self.targetSpan = targetSpan
    }
}
