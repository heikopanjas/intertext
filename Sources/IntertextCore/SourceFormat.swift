/// How Intertext reads a source document.
public enum SourceFormat: Sendable, Equatable {
    case org
    case markdown
    /// General text, kept verbatim: Intertext infers no headings, links, lists, or paragraphs.
    case text
    /// Source code in the language named by `SourceIdentity.language`, kept verbatim as one
    /// code block.
    case code
    /// A format Intertext doesn't read, such as a construct's original syntax in a raw block.
    case unknown(String)
}
