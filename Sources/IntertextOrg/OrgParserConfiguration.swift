/// Tunable behavior for `OrgParser`.
public struct OrgParserConfiguration: Sendable, Equatable {
    /// Words recognized as heading workflow keywords, e.g. `* TODO Ship it`.
    ///
    /// A leading word is treated as a keyword only when it exactly matches an
    /// entry here — an arbitrary leading all-caps word (`* API design`) is not
    /// a keyword unless configured as one. `#+TODO:` configuration lines are
    /// not read; keywords must be set here.
    public var todoKeywords: Set<String>

    public init(todoKeywords: Set<String> = ["TODO", "DONE"]) {
        self.todoKeywords = todoKeywords
    }

    public static let `default` = OrgParserConfiguration()
}
