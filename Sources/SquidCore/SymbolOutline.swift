/// A document's symbols, in the shape the analysis produced them.
public enum SymbolOutline: Sendable, Hashable {
    /// Symbols that contain their children.
    case hierarchical([DocumentSymbol])
    /// Symbols in a flat list, kept flat.
    case flat([SymbolInformation])
}
