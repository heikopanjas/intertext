import SquidCore
import SquidMarkdown

extension Normalizer {
    /// `nil` for `.blank` trivia — everything else maps to exactly one `Block`.
    func normalizeMarkdownNode(_ node: MarkdownNode) -> (Block, [Diagnostic])? {
        switch node {
            case .frontMatter:
                return nil

            case .heading(let heading):
                let candidates = heading.idComment.map { [($0.id, $0.idSpan)] } ?? []
                let identity = self.validatedID(candidates, carrier: "heading id comment")
                let block = Block.heading(
                    Heading(
                        level: heading.level,
                        title: self.normalizeMarkdownInlines(heading.title),
                        id: identity.id,
                        span: heading.span
                    ))
                return (block, identity.diagnostics)

            case .paragraph(let paragraph):
                let block = Block.paragraph(Paragraph(inlines: self.normalizeMarkdownInlines(paragraph.inlines), span: paragraph.span))
                return (block, [])

            case .fencedCodeBlock(let fencedCodeBlock):
                var diagnostics: [Diagnostic] = []
                if fencedCodeBlock.closingFenceSpan == nil {
                    diagnostics.append(
                        Diagnostic(
                            severity: .warning,
                            message: "unterminated fenced code block",
                            span: fencedCodeBlock.openingFenceSpan
                        ))
                }
                let block = Block.codeBlock(
                    CodeBlock(
                        language: fencedCodeBlock.language,
                        info: fencedCodeBlock.infoString.isEmpty == true ? nil : fencedCodeBlock.infoString,
                        text: self.normalizeLineEndings(fencedCodeBlock.strippedBody),
                        span: fencedCodeBlock.span
                    ))
                return (block, diagnostics)

            case .list(let list):
                var diagnostics: [Diagnostic] = []
                let items = list.items.map { item -> ListItem in
                    var itemBlocks: [Block] = []
                    for node in item.blocks {
                        guard let (itemBlock, nodeDiagnostics) = self.normalizeMarkdownNode(node) else {
                            continue
                        }
                        itemBlocks.append(itemBlock)
                        diagnostics.append(contentsOf: nodeDiagnostics)
                    }
                    return ListItem(blocks: itemBlocks, span: item.span)
                }
                let kind: ListKind
                switch list.kind {
                    case .unordered:
                        kind = .unordered
                    case .ordered(_, let start):
                        kind = .ordered(start: start)
                }
                let block = Block.list(ListBlock(kind: kind, items: items, span: list.span))
                return (block, diagnostics)

            case .blank:
                return nil

            case .unknown(let unknown):
                // Self-describing as raw source; no diagnostic — one note per
                // unsupported construct would be deafening on a real file.
                let block = Block.raw(RawBlock(format: .markdown, text: unknown.text, span: unknown.span))
                return (block, [])
        }
    }

    /// The document ID and metadata from the front matter, if the tree starts with one. Keys
    /// are lowercased; a later entry with the same lowercased key wins.
    func markdownDocumentHeader(_ nodes: [MarkdownNode]) -> (id: String?, metadata: Metadata, diagnostics: [Diagnostic]) {
        guard case .frontMatter(let frontMatter)? = nodes.first else {
            return (nil, Metadata(), [])
        }
        var fields: [String: String] = [:]
        var idCandidates: [(value: String?, span: SourceSpan?)] = []
        var diagnostics = frontMatter.unrecognizedLineSpans.map {
            return Diagnostic(severity: .note, message: "front matter line isn't a top-level key; it stays in the source and is left out of the metadata", span: $0)
        }
        for entry in frontMatter.entries {
            let key = entry.key.lowercased()
            if key == "id" {
                idCandidates.append((entry.value, entry.valueSpan ?? entry.keySpan))
                continue
            }
            guard let value = entry.value else {
                diagnostics.append(Diagnostic(severity: .note, message: "front matter key '\(entry.key)' isn't a flat scalar; it is left out of the metadata", span: entry.span))
                continue
            }
            fields[key] = value
        }
        let identity = self.validatedID(idCandidates, carrier: "front matter id")
        return (identity.id, Metadata(fields: fields), diagnostics + identity.diagnostics)
    }

    func normalizeMarkdownInlines(_ inlines: [MarkdownInline]) -> [Inline] {
        return inlines.map(self.normalizeMarkdownInline)
    }

    private func normalizeMarkdownInline(_ inline: MarkdownInline) -> Inline {
        switch inline {
            case .text(let text):
                return .text(self.normalizeLineEndings(text.text))

            case .link(let link):
                // An empty `label` means the source had no description — see the
                // matching note in Normalizer+Org.swift.
                return .link(
                    Link(
                        destination: self.resolveURL(link.destination),
                        rawDestination: link.destination,
                        label: self.normalizeMarkdownInlines(link.label),
                        title: link.title,
                        address: self.markdownLinkAddress(link.destination),
                        span: link.span,
                        destinationSpan: link.destinationSpan
                    ))

            case .emphasis(let emphasis):
                let children = self.normalizeMarkdownInlines(emphasis.children)
                switch emphasis.marker {
                    case .asterisk, .underscore:
                        return .emphasis(children)
                    case .doubleAsterisk, .doubleUnderscore:
                        return .strong(children)
                }

            case .codeSpan(let codeSpan):
                return .code(self.normalizeLineEndings(codeSpan.text))
        }
    }
}
