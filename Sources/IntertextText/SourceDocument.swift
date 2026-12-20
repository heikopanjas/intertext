import IntertextCore

/// A document's exact source text, together with its identity and revision.
///
/// The source document is the authority for the text: parsers, analysis, and language
/// servers read its snapshots, never a normalized projection. Tabs, trailing spaces, blank
/// lines, and every line terminator are kept byte for byte.
public struct SourceDocument: Sendable {
    public let identity: SourceIdentity
    /// Advances with every successful edit.
    public private(set) var revision: SourceRevision
    /// The current text. Snapshots taken earlier stay unchanged by later edits.
    public private(set) var text: TextSnapshot

    public init(identity: SourceIdentity, text: TextSnapshot, revision: SourceRevision = .initial) {
        self.identity = identity
        self.text = text
        self.revision = revision
    }

    /// Replaces `range`, UTF-8 offsets on scalar boundaries, with `replacement` as one change
    /// and advances the revision. An empty range inserts. The replacement is inserted as
    /// written, including its line terminators.
    ///
    /// Throws ``TextEditError/invalidRange(_:)`` when the range lies outside the text or splits
    /// a scalar; then neither the text nor the revision changes.
    public mutating func replace(_ range: Range<Int>, with replacement: String) throws(TextEditError) -> Void {
        guard let text = self.text.replacing(range, with: replacement) else {
            throw TextEditError.invalidRange(range)
        }
        self.text = text
        self.revision = self.revision.next
    }

    /// Applies all `replacements` as one change and advances the revision once. Every range
    /// refers to the current text; see `TextSnapshot.replacing(_:)`.
    /// An empty list changes nothing and keeps the revision.
    ///
    /// Returns the change as applied, with the replacements that undo it. Throws
    /// ``TextEditError`` when a range is invalid or two ranges overlap; then neither the text
    /// nor the revision changes.
    public mutating func replace(_ replacements: [TextReplacement]) throws(TextEditError) -> TextChange {
        let (text, change) = try self.text.change(replacements)
        if replacements.isEmpty == false {
            self.text = text
            self.revision = self.revision.next
        }
        return change
    }
}
