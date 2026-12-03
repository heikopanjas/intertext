/// A heading's stable in-file ID. Headings reached only by anchor have none.
public struct HeadingID: Sendable, Hashable {
    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }
}
