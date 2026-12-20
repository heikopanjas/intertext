/// A stable fragment identity inside a document.
public struct FragmentID: Sendable, Hashable {
    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }
}
