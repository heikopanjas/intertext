/// How a transclusion shows its content.
public enum TransclusionDisplayMode: Sendable, Equatable {
    /// As running text inside the surrounding paragraph flow.
    case inline
    /// Framed as a block quote.
    case blockQuote
    /// Shortened to `maxLength` grapheme clusters of visible text; `nil` keeps only the first
    /// block.
    case excerpt(maxLength: Int?)
    /// The whole selected content.
    case full
}
