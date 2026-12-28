import IntertextCore

/// Strips every `SourceSpan` from a `Document` so two documents built from
/// different source formats can be compared purely on structure and content.
func stripSpans(_ document: Document) -> Document {
    return Document(metadata: document.metadata, blocks: document.blocks.map(stripSpans))
}

func stripSpans(_ block: Block) -> Block {
    switch block {
        case .heading(let heading):
            return .heading(
                Heading(
                    level: heading.level,
                    title: heading.title.map(stripSpans),
                    todoKeyword: heading.todoKeyword,
                    tags: heading.tags,
                    progress: heading.progress.map { ProgressCookie(kind: $0.kind) },
                    span: nil
                ))
        case .paragraph(let paragraph):
            return .paragraph(Paragraph(inlines: paragraph.inlines.map(stripSpans), span: nil))
        case .list(let list):
            return .list(ListBlock(kind: list.kind, items: list.items.map(stripSpans), span: nil))
        case .codeBlock(let codeBlock):
            return .codeBlock(CodeBlock(language: codeBlock.language, info: codeBlock.info, text: codeBlock.text, span: nil))
        case .quote(let blocks):
            return .quote(blocks.map(stripSpans))
        case .table(let table):
            return .table(Table(rows: table.rows.map { TableRow($0.content) }, span: nil))
        case .thematicBreak:
            return .thematicBreak(nil)
        case .transclusion(let transclusion):
            guard case .link(let link) = stripSpans(Inline.link(transclusion.link)) else {
                return block
            }
            return .transclusion(TransclusionBlock(link: link, displayMode: transclusion.displayMode, selection: transclusion.selection))
        case .verbatim(let verbatim):
            return .verbatim(VerbatimBlock(text: verbatim.text))
        case .raw(let raw):
            return .raw(RawBlock(format: raw.format, text: raw.text, span: nil))
    }
}

private func stripSpans(_ item: ListItem) -> ListItem {
    return ListItem(blocks: item.blocks.map(stripSpans), checkbox: item.checkbox, progress: item.progress.map { ProgressCookie(kind: $0.kind) }, span: nil)
}

func stripSpans(_ inline: Inline) -> Inline {
    switch inline {
        case .text(let text):
            return .text(text)
        case .emphasis(let inlines):
            return .emphasis(inlines.map(stripSpans))
        case .strong(let inlines):
            return .strong(inlines.map(stripSpans))
        case .underline(let inlines):
            return .underline(inlines.map(stripSpans))
        case .strikethrough(let inlines):
            return .strikethrough(inlines.map(stripSpans))
        case .code(let code):
            return .code(code)
        case .link(let link):
            return .link(
                Link(
                    destination: link.destination,
                    rawDestination: link.rawDestination,
                    label: link.label.map(stripSpans),
                    title: link.title,
                    span: nil
                ))
        case .image(let image):
            return .image(Image(source: image.source, rawSource: image.rawSource, altText: image.altText.map(stripSpans), span: nil))
        case .lineBreak:
            return .lineBreak(nil)
        case .raw(let raw):
            return .raw(RawInline(format: raw.format, text: raw.text, span: nil))
    }
}
