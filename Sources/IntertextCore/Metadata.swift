/// Document-level metadata normalized from source-specific formats.
public struct Metadata: Sendable, Equatable {
    public var fields: [String: String]

    public init(fields: [String: String] = [:]) {
        self.fields = fields
    }
}
