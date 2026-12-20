/// Where a stretch of normalized text came from in the source.
///
/// Normalization changes text in only a few ways: it turns CRLF and CR into LF and strips a
/// code block's indentation. A list of origins that tiles a normalized text records exactly
/// those changes, so positions map back to the source without reparsing.
public struct TextOrigin: Sendable, Hashable {
    /// The UTF-8 range in the normalized text.
    public var text: Range<Int>
    /// The UTF-8 range in the source.
    public var source: Range<Int>

    public init(text: Range<Int>, source: Range<Int>) {
        self.text = text
        self.source = source
    }

    /// `true` when the two ranges have the same length, so every offset inside maps one to
    /// one. Otherwise only the ends map, as for a CRLF normalized to one LF.
    public var mapsEveryOffset: Bool {
        return self.text.count == self.source.count
    }
}
