/// How a language writes a comment that fits on one line: a line comment such as `//` or
/// `#`, or a block comment that opens and closes on the same line, such as `/* … */`.
public struct CommentSyntax: Sendable, Hashable {
    /// What opens the comment, such as `//`, `#`, or `<!--`. Must not be empty.
    public var prefix: String
    /// What closes it, such as `*/` or `-->`; empty for a line comment.
    public var suffix: String

    public init(prefix: String, suffix: String = "") {
        self.prefix = prefix
        self.suffix = suffix
    }

    /// The marker line's text for `id`, without a line terminator, such as
    /// `// intertext-id: 3f2a` or `/* intertext-id: 3f2a */`.
    public func marker(id: String) -> String {
        let suffix = self.suffix.isEmpty == true ? "" : " " + self.suffix
        return "\(self.prefix) intertext-id: \(id)\(suffix)"
    }
}
