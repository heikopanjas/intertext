import IntertextCore

/// What a run is besides styled text. Decorations carry no source positions, so a run's
/// decorations stay equal when an edit elsewhere moves it.
public enum RunDecoration: Sendable, Hashable {
    /// Part of a link's label.
    case link(destination: String, address: LinkAddress?)
    /// Part of an image's alt text.
    case image(source: String)
    /// Inline code.
    case code
    /// Source-specific text with no normalized meaning, such as a Markdown comment.
    case raw
}
