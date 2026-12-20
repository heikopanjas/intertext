/// A name for a heading or block inside a document, as a link writes it.
public enum Anchor: Sendable, Hashable {
    /// Markdown `#typography`: a heading's GitHub-style slug.
    case slug(String)
    /// org `::*Typography`: a heading's title, matched exactly.
    case headingTitle(String)
    /// org `::#typography`: a heading's `CUSTOM_ID` property.
    case customID(String)
    /// org `::style-rules`: a block's `#+NAME:` label.
    case name(String)
}
