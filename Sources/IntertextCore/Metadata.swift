/// Document-level metadata normalized from source-specific formats.
public struct Metadata: Sendable, Equatable {
    /// Every keyword or front matter entry by lowercased key; for a repeated key, the last
    /// one wins.
    public var fields: [String: String]
    /// The document's own tags, in source order and without repeats: the tags of every org
    /// `#+FILETAGS:` line, merged, without their colons, or the comma-separated values of a
    /// Markdown front matter `tags` entry, trimmed. Heading tags aren't included.
    public var tags: [String]

    public init(fields: [String: String] = [:], tags: [String] = []) {
        self.fields = fields
        self.tags = tags
    }
}
