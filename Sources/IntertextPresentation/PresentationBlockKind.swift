/// What a presentation block shows.
public enum PresentationBlockKind: Sendable, Hashable {
    case heading(level: Int, todoKeyword: String?, tags: [String])
    case paragraph
    case codeBlock(language: String?)
    /// A transclusion's own line: its runs are the link label. The transcluded content
    /// follows as generated blocks inside a `.transclusion` container.
    case transclusion
    case table
    case thematicBreak
    /// A plain text document's text, exactly as written.
    case verbatim
    /// Source kept as text because Intertext has no normalized form for it.
    case raw
}
