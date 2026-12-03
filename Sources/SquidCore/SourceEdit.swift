/// One replacement in one source text: `range` is replaced by `replacement`; an empty range
/// inserts.
///
/// Interim contract until revisioned transactions exist: an edit is only valid for the exact
/// text it was computed from. Apply it to that text, or recompute it.
public struct SourceEdit: Sendable, Equatable {
    public var range: SourceSpan
    public var replacement: String

    public init(range: SourceSpan, replacement: String) {
        self.range = range
        self.replacement = replacement
    }

    /// `source` with this edit applied.
    /// - Parameter source: The exact text the edit was computed from.
    /// - Returns: The edited text, or `nil` when `range` doesn't fall on character boundaries
    ///   of `source`.
    public func applied(to source: String) -> String? {
        guard let replaced = source.substring(in: self.range) else {
            return nil
        }
        return String(source[..<replaced.startIndex]) + self.replacement + String(source[replaced.endIndex...])
    }
}
