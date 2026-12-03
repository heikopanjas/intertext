/// A symbol in a hierarchical outline, such as a type containing its methods.
public struct DocumentSymbol: Sendable, Hashable {
    public var name: String
    /// More about the symbol, such as a function's signature.
    public var detail: String?
    public var kind: SymbolKind
    /// The UTF-8 range of the whole declaration, including its body and comments.
    public var range: Range<Int>
    /// The UTF-8 range to reveal when the symbol is selected, such as its name. Lies inside
    /// `range`.
    public var selectionRange: Range<Int>
    public var children: [DocumentSymbol]

    public init(name: String, detail: String? = nil, kind: SymbolKind, range: Range<Int>, selectionRange: Range<Int>, children: [DocumentSymbol] = []) {
        self.name = name
        self.detail = detail
        self.kind = kind
        self.range = range
        self.selectionRange = selectionRange
        self.children = children
    }
}
