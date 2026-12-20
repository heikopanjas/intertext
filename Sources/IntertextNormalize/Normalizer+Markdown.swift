import IntertextCore
import IntertextMarkdown

extension Normalizer {
    typealias IDCandidates = [(value: String?, span: SourceSpan?)]

    /// `nil` for trivia: blank lines, front matter, and ID lines, whose IDs `normalize(markdown:)`
    /// passes to the next block as `idCandidates`. A block that can't carry them warns.
    func normalizeMarkdownNode(_ node: MarkdownNode, idCandidates: IDCandidates = []) -> (Block, BlockOrigin, [Diagnostic])? {
        switch node {
            case .frontMatter:
                return nil

            case .idLine:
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
                let origin = BlockOrigin(span: heading.span, inlines: Self.markdownInlineOrigins(heading.title))
                return (block, origin, identity.diagnostics + Self.danglingIDDiagnostics(idCandidates))

            case .paragraph(let paragraph):
                if let transclusion = self.markdownTransclusion(paragraph) {
                    return (transclusion.block, transclusion.origin, transclusion.diagnostics + Self.danglingIDDiagnostics(idCandidates))
                }
                let extracted = Self.extractingIDComments(paragraph.inlines)
                let identity = self.validatedID(idCandidates + extracted.candidates, carrier: "paragraph id comment")
                let block = Block.paragraph(Paragraph(inlines: self.normalizeMarkdownInlines(extracted.inlines), id: identity.id, span: paragraph.span))
                return (block, BlockOrigin(span: paragraph.span, inlines: Self.markdownInlineOrigins(extracted.inlines)), identity.diagnostics)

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
                let identity = self.validatedID(idCandidates, carrier: "id comment line")
                let block = Block.codeBlock(
                    CodeBlock(
                        language: fencedCodeBlock.language,
                        info: fencedCodeBlock.infoString.isEmpty == true ? nil : fencedCodeBlock.infoString,
                        text: self.normalizeLineEndings(fencedCodeBlock.strippedBody),
                        id: identity.id,
                        span: fencedCodeBlock.span
                    ))
                var text: [TextOrigin] = []
                if let body = fencedCodeBlock.bodySpan {
                    text = Self.lineOrigins(fencedCodeBlock.body, at: body.start.utf8Offset, stripping: fencedCodeBlock.indentation)
                }
                return (block, BlockOrigin(span: fencedCodeBlock.span, text: text), diagnostics + identity.diagnostics)

            case .list(let list):
                var diagnostics: [Diagnostic] = []
                var origins: [BlockOrigin] = []
                let items = list.items.map { item -> ListItem in
                    let normalized = self.normalizeMarkdownListItem(item)
                    diagnostics.append(contentsOf: normalized.diagnostics)
                    origins.append(normalized.origin)
                    return normalized.item
                }
                let kind: ListKind
                switch list.kind {
                    case .unordered:
                        kind = .unordered
                    case .ordered(_, let start):
                        kind = .ordered(start: start)
                }
                let identity = self.validatedID(idCandidates, carrier: "id comment line")
                let block = Block.list(ListBlock(kind: kind, items: items, id: identity.id, span: list.span))
                return (block, BlockOrigin(span: list.span, children: origins), diagnostics + identity.diagnostics)

            case .blank:
                return nil

            case .unknown(let unknown):
                // Self-describing as raw source; no diagnostic — one note per
                // unsupported construct would be deafening on a real file.
                let block = Block.raw(RawBlock(format: .markdown, text: unknown.text, span: unknown.span))
                let origin = BlockOrigin(span: unknown.span, text: Self.verbatimOrigins(unknown.text, at: unknown.span.start.utf8Offset))
                return (block, origin, Self.danglingIDDiagnostics(idCandidates))
        }
    }

    /// An ID comment in a list item's own paragraphs identifies the whole item, sublists
    /// included; those paragraphs get no ID of their own.
    private func normalizeMarkdownListItem(_ item: MarkdownListItem) -> (item: ListItem, origin: BlockOrigin, diagnostics: [Diagnostic]) {
        var blocks: [Block] = []
        var origins: [BlockOrigin] = []
        var diagnostics: [Diagnostic] = []
        var candidates: IDCandidates = []
        for node in item.blocks {
            if case .paragraph(let paragraph) = node, self.markdownTransclusion(paragraph) == nil {
                let extracted = Self.extractingIDComments(paragraph.inlines)
                candidates += extracted.candidates
                blocks.append(.paragraph(Paragraph(inlines: self.normalizeMarkdownInlines(extracted.inlines), span: paragraph.span)))
                origins.append(BlockOrigin(span: paragraph.span, inlines: Self.markdownInlineOrigins(extracted.inlines)))
                continue
            }
            guard let (block, origin, nodeDiagnostics) = self.normalizeMarkdownNode(node) else {
                continue
            }
            blocks.append(block)
            origins.append(origin)
            diagnostics.append(contentsOf: nodeDiagnostics)
        }
        let identity = self.validatedID(candidates, carrier: "list item id comment")
        let normalized = ListItem(blocks: blocks, id: identity.id, checkbox: item.checkbox, checkboxSpan: item.checkboxSpan, span: item.span)
        return (normalized, BlockOrigin(span: item.span, children: origins), diagnostics + identity.diagnostics)
    }

    /// A paragraph holding one link and a transclusion marker, apart from spaces, is a
    /// transclusion.
    private func markdownTransclusion(_ paragraph: MarkdownParagraph) -> (block: Block, origin: BlockOrigin, diagnostics: [Diagnostic])? {
        let significant = paragraph.inlines.filter { inline in
            if case .text(let text) = inline {
                return text.text.allSatisfy(\.isWhitespace) == false
            }
            return true
        }
        guard significant.count == 2, case .link(let link) = significant[0], case .transclusionMarker(let marker) = significant[1] else {
            return nil
        }
        let options = Self.transclusionOptions(marker.options, keyPrefix: "", displayKey: nil)
        let block = TransclusionBlock(link: self.normalizedMarkdownLink(link), displayMode: options.displayMode, selection: options.selection, span: paragraph.span)
        let origin = BlockOrigin(span: paragraph.span, inlines: Self.markdownInlineOrigins(link.label))
        return (.transclusion(block), origin, Self.unsupportedOptionDiagnostics(options.unsupported, span: marker.optionsSpan))
    }

    /// `inlines` without their top-level ID comments, which become ID candidates. Spaces
    /// before a removed comment are dropped with it.
    private static func extractingIDComments(_ inlines: [MarkdownInline]) -> (inlines: [MarkdownInline], candidates: IDCandidates) {
        var kept: [MarkdownInline] = []
        var candidates: IDCandidates = []
        for inline in inlines {
            guard case .idComment(let comment) = inline else {
                kept.append(inline)
                continue
            }
            candidates.append((comment.id, comment.idSpan))
            if case .text(var text)? = kept.last {
                while text.text.last == " " {
                    text.text.removeLast()
                }
                kept.removeLast()
                if text.text.isEmpty == false {
                    kept.append(.text(text))
                }
            }
        }
        return (kept, candidates)
    }

    static func danglingIDDiagnostics(_ candidates: IDCandidates) -> [Diagnostic] {
        return candidates.map {
            return Diagnostic(severity: .warning, message: "id comment line isn't directly above a paragraph, list, or code block; the ID is ignored", span: $0.span)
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
        let tags = fields["tags"]?.split(separator: ",") ?? []
        let identity = self.validatedID(idCandidates, carrier: "front matter id")
        return (identity.id, Metadata(fields: fields, tags: Self.tags(tags)), diagnostics + identity.diagnostics)
    }

    func normalizeMarkdownInlines(_ inlines: [MarkdownInline]) -> [Inline] {
        return inlines.compactMap(self.normalizeMarkdownInline)
    }

    /// `nil` for text that is only line indentation.
    private func normalizeMarkdownInline(_ inline: MarkdownInline) -> Inline? {
        switch inline {
            case .text(let text):
                let prose = self.normalizeProse(text.text, startsLine: text.span.start.column == 1)
                return prose.isEmpty == true ? nil : .text(prose)

            case .link(let link):
                return .link(self.normalizedMarkdownLink(link))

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

            case .idComment(let comment):
                // Only top-level comments in a paragraph identify it; elsewhere it stays source.
                return .raw(RawInline(format: .markdown, text: comment.text, span: comment.span))

            case .transclusionMarker(let marker):
                return .raw(RawInline(format: .markdown, text: marker.text, span: marker.span))
        }
    }

    /// The origins of `inlines`, one per inline that `normalizeMarkdownInlines(_:)` keeps.
    static func markdownInlineOrigins(_ inlines: [MarkdownInline]) -> [InlineOrigin] {
        return inlines.compactMap { inline -> InlineOrigin? in
            switch inline {
                case .text(let text):
                    let origins = Self.proseOrigins(text.text, at: text.span.start.utf8Offset, startsLine: text.span.start.column == 1)
                    return origins.isEmpty == true ? nil : InlineOrigin(span: text.span, text: origins)
                case .link(let link):
                    return InlineOrigin(span: link.span, children: Self.markdownInlineOrigins(link.label))
                case .emphasis(let emphasis):
                    return InlineOrigin(span: emphasis.span, children: Self.markdownInlineOrigins(emphasis.children))
                case .codeSpan(let codeSpan):
                    return InlineOrigin(span: codeSpan.span, text: Self.lineOrigins(codeSpan.text, at: codeSpan.contentSpan.start.utf8Offset))
                case .idComment(let comment):
                    return InlineOrigin(span: comment.span, text: Self.verbatimOrigins(comment.text, at: comment.span.start.utf8Offset))
                case .transclusionMarker(let marker):
                    return InlineOrigin(span: marker.span, text: Self.verbatimOrigins(marker.text, at: marker.span.start.utf8Offset))
            }
        }
    }

    /// An empty `label` means the source had no description; see `normalizedOrgLink`.
    func normalizedMarkdownLink(_ link: MarkdownLink) -> Link {
        return Link(
            destination: self.resolveURL(link.destination),
            rawDestination: link.destination,
            label: self.normalizeMarkdownInlines(link.label),
            title: link.title,
            address: self.markdownLinkAddress(link.destination),
            span: link.span,
            destinationSpan: link.destinationSpan
        )
    }
}
