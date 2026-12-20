/// A half-open source range from `start` to `end`.
public struct SourceSpan: Sendable, Equatable, Hashable {
    public let start: SourceLocation
    public let end: SourceLocation

    public init(start: SourceLocation, end: SourceLocation) {
        self.start = start
        self.end = end
    }
}
