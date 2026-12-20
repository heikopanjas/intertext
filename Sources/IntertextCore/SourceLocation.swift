/// A stable source coordinate that can be serialized and mapped back to text.
public struct SourceLocation: Sendable, Equatable, Hashable {
    public let utf8Offset: Int
    public let line: Int
    public let column: Int

    public init(utf8Offset: Int, line: Int, column: Int) {
        self.utf8Offset = utf8Offset
        self.line = line
        self.column = column
    }
}
