import IntertextCore
import IntertextOrg

extension Normalizer {
    /// `nil` for `.blank` trivia — everything else maps to exactly one `Block`.
    func normalizeOrgNode(_ node: OrgNode) -> (Block, BlockOrigin, [Diagnostic])? {
        switch node {
            case .heading(let heading):
                // The planning line has no semantic model yet; it stays in the syntax tree.
                let identity = self.validatedID(Self.idCandidates(in: heading.propertyDrawer), carrier: "heading :ID: property")
                let block = Block.heading(
                    Heading(
                        level: heading.level,
                        title: self.normalizeOrgInlines(heading.title),
                        todoKeyword: heading.todoKeyword,
                        tags: heading.tags,
                        id: identity.id,
                        customID: heading.propertyDrawer?.properties.last(where: { $0.name.uppercased() == "CUSTOM_ID" })?.value,
                        progress: heading.progress,
                        span: heading.span
                    ))
                return (block, BlockOrigin(span: heading.span, inlines: Self.orgInlineOrigins(heading.title)), identity.diagnostics)

            case .paragraph(let paragraph):
                let block = Block.paragraph(Paragraph(inlines: self.normalizeOrgInlines(paragraph.inlines), span: paragraph.span))
                return (block, BlockOrigin(span: paragraph.span, inlines: Self.orgInlineOrigins(paragraph.inlines)), [])

            case .sourceBlock(let sourceBlock):
                var diagnostics: [Diagnostic] = []
                if sourceBlock.endSpan == nil {
                    diagnostics.append(
                        Diagnostic(
                            severity: .warning,
                            message: "unterminated #+BEGIN_SRC block",
                            span: sourceBlock.beginSpan
                        ))
                }
                let block = Block.codeBlock(
                    CodeBlock(
                        language: sourceBlock.language,
                        info: sourceBlock.headerArguments.isEmpty == true ? nil : sourceBlock.headerArguments,
                        text: self.normalizeLineEndings(sourceBlock.strippedBody),
                        span: sourceBlock.span
                    ))
                var text: [TextOrigin] = []
                if let body = sourceBlock.bodySpan {
                    text = Self.lineOrigins(sourceBlock.body, at: body.start.utf8Offset, stripping: sourceBlock.indentation)
                }
                return (block, BlockOrigin(span: sourceBlock.span, text: text), diagnostics)

            case .list(let list):
                var diagnostics: [Diagnostic] = []
                var origins: [BlockOrigin] = []
                let items = list.items.map { item -> ListItem in
                    var itemBlocks: [Block] = []
                    var itemOrigins: [BlockOrigin] = []
                    for node in item.blocks {
                        guard let (itemBlock, itemOrigin, nodeDiagnostics) = self.normalizeOrgNode(node) else {
                            continue
                        }
                        itemBlocks.append(itemBlock)
                        itemOrigins.append(itemOrigin)
                        diagnostics.append(contentsOf: nodeDiagnostics)
                    }
                    origins.append(BlockOrigin(span: item.span, children: itemOrigins))
                    return ListItem(blocks: itemBlocks, checkbox: item.checkbox, checkboxSpan: item.checkboxSpan, progress: item.progress, span: item.span)
                }
                let kind: ListKind
                switch list.kind {
                    case .unordered:
                        kind = .unordered
                    case .ordered(_, let start):
                        kind = .ordered(start: start)
                }
                let block = Block.list(ListBlock(kind: kind, items: items, span: list.span))
                return (block, BlockOrigin(span: list.span, children: origins), diagnostics)

            case .table(let table):
                let rows = table.rows.map { row -> TableRow in
                    switch row.content {
                        case .rule:
                            return TableRow(.rule, span: row.span)
                        case .cells(let cells):
                            return TableRow(.cells(cells.map { TableCell(inlines: self.normalizeOrgInlines($0.inlines), span: $0.span) }), span: row.span)
                    }
                }
                let origins = table.rows.map { row -> BlockOrigin in
                    guard case .cells(let cells) = row.content else {
                        return BlockOrigin(span: row.span)
                    }
                    return BlockOrigin(span: row.span, children: cells.map { BlockOrigin(span: $0.span, inlines: Self.orgInlineOrigins($0.inlines)) })
                }
                return (.table(Table(rows: rows, span: table.span)), BlockOrigin(span: table.span, children: origins), [])

            case .keyword:
                // Document keywords become metadata (see `orgDocumentHeader`); attached
                // affiliated keywords annotate the next block in `normalize(org:)`.
                return nil

            case .transclusion(let transclusion):
                return self.orgTransclusion(transclusion)

            case .propertyDrawer:
                return nil

            case .blank:
                return nil

            case .unknown(let unknown):
                // Self-describing as raw source; no diagnostic — one note per
                // unsupported construct would be deafening on a real file.
                let block = Block.raw(RawBlock(format: .org, text: unknown.text, span: unknown.span))
                return (block, BlockOrigin(span: unknown.span, text: Self.verbatimOrigins(unknown.text, at: unknown.span.start.utf8Offset)), [])
        }
    }

    /// The document ID and metadata from the file-level property drawer and the document
    /// keywords, in source order, so a later entry with the same lowercased key wins.
    func orgDocumentHeader(_ nodes: [OrgNode]) -> (id: String?, metadata: Metadata, diagnostics: [Diagnostic]) {
        var fields: [String: String] = [:]
        var tags: [Substring] = []
        var identity: (id: String?, diagnostics: [Diagnostic]) = (nil, [])
        for node in nodes {
            if case .propertyDrawer(let drawer) = node {
                for property in drawer.properties where Self.isIDProperty(property) == false {
                    fields[property.name.lowercased()] = property.value
                }
                identity = self.validatedID(Self.idCandidates(in: drawer), carrier: "file :ID: property")
            }
            if case .keyword(let keyword) = node {
                if OrgKeyword.isAffiliated(key: keyword.key) == false {
                    fields[keyword.key.lowercased()] = keyword.value
                }
                if keyword.key.uppercased() == "FILETAGS" {
                    // As org does, at colons and at white space: `:a:b:` and `a b` are the same tags.
                    tags += keyword.value.split { $0 == ":" || $0.isWhitespace == true }
                }
            }
        }
        return (identity.id, Metadata(fields: fields, tags: Self.tags(tags)), identity.diagnostics)
    }

    /// An empty `label` means the source had no description: no `[.text(target)]` is
    /// synthesized, since falling back to the destination is a presentation decision.
    func normalizedOrgLink(_ link: OrgLink) -> Link {
        let target = OrgLinkEscape.unescaped(link.target)
        return Link(
            destination: self.resolveURL(target),
            rawDestination: link.target,
            label: self.normalizeOrgInlines(link.label),
            address: self.orgLinkAddress(target),
            span: link.span,
            destinationSpan: link.targetSpan
        )
    }

    /// `block` with its `#+NAME:` label and fragment ID, for the blocks that can carry them.
    func annotated(_ block: Block, name: String?, id: String?) -> Block {
        switch block {
            case .paragraph(var paragraph):
                paragraph.name = name
                paragraph.id = id
                return .paragraph(paragraph)
            case .list(var list):
                list.name = name
                list.id = id
                return .list(list)
            case .codeBlock(var codeBlock):
                codeBlock.name = name
                codeBlock.id = id
                return .codeBlock(codeBlock)
            default:
                return block
        }
    }

    /// The keyword `node` is, when it is attached to the next element.
    static func attachedKeyword(_ node: OrgNode) -> OrgKeyword? {
        guard case .keyword(let keyword) = node, keyword.isAttachedToNextElement == true else {
            return nil
        }
        return keyword
    }

    /// The `:id` value of an `#+ATTR_INTERTEXT:` keyword, as an ID candidate; `nil` when it has no
    /// `:id` key. A missing value makes the candidate unusable.
    static func intertextIDCandidate(_ keyword: OrgKeyword) -> (value: String?, span: SourceSpan?)? {
        let tokens = keyword.value.split(separator: " ")
        guard let key = tokens.firstIndex(of: ":id") else {
            return nil
        }
        let value = tokens.dropFirst(key + 1).first.flatMap { $0.hasPrefix(":") == true ? nil : String($0) }
        return (value, keyword.valueSpan)
    }

    private static func isIDProperty(_ property: OrgProperty) -> Bool {
        return property.name.uppercased() == "ID"
    }

    private static func idCandidates(in drawer: OrgPropertyDrawer?) -> [(value: String?, span: SourceSpan?)] {
        let properties = drawer?.properties ?? []
        return properties.filter(Self.isIDProperty).map { ($0.value, $0.valueSpan ?? $0.span) }
    }

    /// The origins of `inlines`, one per inline that `normalizeOrgInlines(_:)` keeps.
    static func orgInlineOrigins(_ inlines: [OrgInline]) -> [InlineOrigin] {
        return inlines.compactMap { inline -> InlineOrigin? in
            switch inline {
                case .text(let text):
                    let origins = Self.proseOrigins(text.text, at: text.span.start.utf8Offset, startsLine: text.span.start.column == 1)
                    return origins.isEmpty == true ? nil : InlineOrigin(span: text.span, text: origins)
                case .link(let link):
                    return InlineOrigin(span: link.span, children: Self.orgInlineOrigins(link.label))
                case .emphasis(let emphasis):
                    return InlineOrigin(span: emphasis.span, children: Self.orgInlineOrigins(emphasis.children))
                case .literal(let literal):
                    return InlineOrigin(span: literal.span, text: Self.lineOrigins(literal.text, at: literal.contentSpan.start.utf8Offset))
            }
        }
    }

    func normalizeOrgInlines(_ inlines: [OrgInline]) -> [Inline] {
        return inlines.compactMap(self.normalizeOrgInline)
    }

    /// `nil` for text that is only line indentation.
    private func normalizeOrgInline(_ inline: OrgInline) -> Inline? {
        switch inline {
            case .text(let text):
                let prose = self.normalizeProse(text.text, startsLine: text.span.start.column == 1)
                return prose.isEmpty == true ? nil : .text(prose)

            case .link(let link):
                return .link(self.normalizedOrgLink(link))

            case .emphasis(let emphasis):
                let children = self.normalizeOrgInlines(emphasis.children)
                switch emphasis.marker {
                    case .asterisk:
                        return .strong(children)
                    case .slash:
                        return .emphasis(children)
                    case .underscore:
                        return .underline(children)
                    case .plus:
                        return .strikethrough(children)
                }

            case .literal(let literal):
                // Both `~` and `=` mean the same thing semantically — a single
                // verbatim code span — so there is no marker switch here.
                return .code(self.normalizeLineEndings(literal.text))
        }
    }
}
