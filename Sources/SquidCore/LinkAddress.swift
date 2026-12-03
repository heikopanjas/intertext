/// What a link points at, as written, parsed from its format's syntax into a format-neutral
/// form. Resolving it to an actual target is the index's job.
public enum LinkAddress: Sendable, Hashable {
    /// A path to a file, decoded (Markdown percent-encoding removed), relative to the linking
    /// document's directory or, with a leading `/`, to its workspace root.
    case path(String, anchor: Anchor?)
    /// An `id:` link to a document, heading, or fragment.
    case id(String)
    /// An anchor in the linking document itself.
    case anchor(Anchor)
    /// A destination with any other URL scheme, such as `https:` or `mailto:`.
    case url(String)
}
