/// A normalized block-level document unit.
public enum Block: Sendable, Equatable {
    case heading(Heading)
    case paragraph(Paragraph)
    case list(ListBlock)
    case codeBlock(CodeBlock)
    case quote([Block])
    case table(Table)
    case thematicBreak(SourceSpan?)
    case transclusion(TransclusionBlock)
    case verbatim(VerbatimBlock)
    case raw(RawBlock)
}
