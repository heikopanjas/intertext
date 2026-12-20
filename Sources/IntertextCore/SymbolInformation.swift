/// A symbol in a flat list, as older language servers report them.
///
/// The container name is a label only: Intertext never rebuilds a hierarchy from it or from
/// overlapping ranges.
public struct SymbolInformation: Sendable, Hashable {
    public var name: String
    public var kind: SymbolKind
    /// The UTF-8 range of the declaration.
    public var range: Range<Int>
    /// The name of the symbol containing this one, as the server reports it.
    public var containerName: String?

    public init(name: String, kind: SymbolKind, range: Range<Int>, containerName: String? = nil) {
        self.name = name
        self.kind = kind
        self.range = range
        self.containerName = containerName
    }
}
