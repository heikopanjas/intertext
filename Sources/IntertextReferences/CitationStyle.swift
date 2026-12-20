/// Citation rendering information for transclusions.
public struct CitationStyle: Sendable, Equatable {
    public var label: String?

    public init(label: String? = nil) {
        self.label = label
    }
}
