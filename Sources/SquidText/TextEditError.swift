/// Why an edit to a `SourceDocument` was rejected. A rejected edit changes nothing.
public enum TextEditError: Error, Sendable, Equatable {
    /// The range lies outside the text or splits a Unicode scalar.
    case invalidRange(Range<Int>)
    /// Two replacements in one change overlap.
    case overlappingReplacements(Range<Int>, Range<Int>)
}
