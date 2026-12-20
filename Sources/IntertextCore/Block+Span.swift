extension Block {
    /// The block's source span; `nil` for block quotes, which carry none yet, and for blocks
    /// built without one.
    public var span: SourceSpan? {
        switch self {
            case .heading(let heading):
                return heading.span
            case .paragraph(let paragraph):
                return paragraph.span
            case .list(let list):
                return list.span
            case .codeBlock(let codeBlock):
                return codeBlock.span
            case .quote:
                return nil
            case .table(let table):
                return table.span
            case .thematicBreak(let span):
                return span
            case .transclusion(let transclusion):
                return transclusion.span
            case .verbatim(let verbatim):
                return verbatim.span
            case .raw(let raw):
                return raw.span
        }
    }
}
