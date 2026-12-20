/// Validation for the stable IDs that documents, headings, and fragments carry in their source.
///
/// A valid ID is non-empty and contains no whitespace, no control or format characters, and
/// none of `[`, `]`, `<`, `>`. Those limits let every carrier hold an ID unescaped: org drawer
/// values and keywords, YAML front matter, HTML comments, and `id:` link destinations. Excluding
/// `>` also rules out `-->`, which would end an HTML comment early.
package enum StableIdentifier {
    private static let forbiddenScalars: Set<Unicode.Scalar> = ["[", "]", "<", ">"]

    /// Whether `value` is a valid stable ID.
    /// - Parameter value: The ID text exactly as it appears in the source.
    /// - Returns: `true` when `value` satisfies every rule above.
    package static func isValid(_ value: some StringProtocol) -> Bool {
        guard value.isEmpty == false else {
            return false
        }
        return value.unicodeScalars.allSatisfy(Self.isAllowed)
    }

    private static func isAllowed(_ scalar: Unicode.Scalar) -> Bool {
        let category = scalar.properties.generalCategory
        return scalar.properties.isWhitespace == false
            && category != .control
            && category != .format
            && Self.forbiddenScalars.contains(scalar) == false
    }
}
