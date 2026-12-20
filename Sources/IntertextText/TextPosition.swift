/// An external position as LSP counts it: a zero-based line and a zero-based column in code
/// units of a `PositionEncoding`.
///
/// Unlike `SourceLocation`, which counts grapheme clusters, a position can fall inside a
/// cluster, for example between a letter and its combining accent.
public struct TextPosition: Sendable, Hashable {
    public var line: Int
    public var character: Int

    public init(line: Int, character: Int) {
        self.line = line
        self.character = character
    }
}
