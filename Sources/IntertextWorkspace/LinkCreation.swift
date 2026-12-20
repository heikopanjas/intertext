import IntertextCore

/// The edits that create a link or transclusion to an ID, and insert that ID into the target
/// when it has none yet.
public struct LinkCreation: Sendable, Equatable {
    /// The target's ID, existing or newly assigned.
    public var id: String
    /// The text inserted into the linking file.
    public var text: String
    /// The target's ID insertion, if any, then the insertion into the linking file. When they
    /// touch two files, apply both or neither.
    public var edits: [FileEdit]

    public init(id: String, text: String, edits: [FileEdit]) {
        self.id = id
        self.text = text
        self.edits = edits
    }
}
