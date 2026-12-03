/// A change applied to a text, together with the replacements that undo it.
public struct TextChange: Sendable, Equatable {
    /// The replacements as applied, in text order, in the coordinates of the text before the
    /// change.
    public let replacements: [TextReplacement]
    /// The replacements that restore the earlier text, in text order, in the coordinates of
    /// the text after the change. Each one covers the text its counterpart inserted.
    public let inverse: [TextReplacement]

    public init(replacements: [TextReplacement], inverse: [TextReplacement]) {
        self.replacements = replacements
        self.inverse = inverse
    }
}
