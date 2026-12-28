import IntertextCore

/// A selector that identifies which document elements a style rule applies to.
public enum StyleSelector: Sendable, Hashable {
    case document
    case paragraph
    case heading(level: Int)
    case codeBlock
    /// The verbatim block of a plain text document.
    case verbatim
    case inlineCode
    case emphasis
    case strong
    case underline
    case strikethrough
    case quote
    case list(depth: Int)
    case table
    case orgTodoKeyword(String)
    case orgPropertyDrawer
    /// The frame around transcluded content, by what the transclusion targets.
    case transclusion(TransclusionTargetKind)
}
