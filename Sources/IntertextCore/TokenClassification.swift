/// What one range of source text is, for styling it, such as a keyword or a parameter.
///
/// Classifications need not cover every character; unclassified text keeps its default
/// style.
public struct TokenClassification: Sendable, Hashable {
    /// The UTF-8 range of the token.
    public var range: Range<Int>
    /// The token type, such as `keyword` or `parameter`.
    public var type: String
    /// Modifiers, such as `declaration` or `readonly`.
    public var modifiers: [String]

    public init(range: Range<Int>, type: String, modifiers: [String] = []) {
        self.range = range
        self.type = type
        self.modifiers = modifiers
    }
}
