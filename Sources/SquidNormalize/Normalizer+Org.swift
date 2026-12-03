import SquidCore
import SquidOrg

extension Normalizer {
    /// `nil` for `.blank` trivia — everything else maps to exactly one `Block`.
    func normalizeOrgNode(_ node: OrgNode) -> (Block, [Diagnostic])? {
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
                        span: heading.span
                    ))
                return (block, identity.diagnostics)

            case .paragraph(let paragraph):
                let block = Block.paragraph(Paragraph(inlines: self.normalizeOrgInlines(paragraph.inlines), span: paragraph.span))
                return (block, [])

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
                return (block, diagnostics)

            case .list(let list):
                var diagnostics: [Diagnostic] = []
                let items = list.items.map { item -> ListItem in
                    var itemBlocks: [Block] = []
                    for node in item.blocks {
                        guard let (itemBlock, nodeDiagnostics) = self.normalizeOrgNode(node) else {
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

            case .keyword:
                // Document keywords become metadata (see `orgDocumentHeader`); affiliated
                // keywords describe the next element and are attached in a later phase.
                return nil

            case .propertyDrawer:
                return nil

            case .blank:
                return nil

            case .unknown(let unknown):
                // Self-describing as raw source; no diagnostic — one note per
                // unsupported construct would be deafening on a real file.
                let block = Block.raw(RawBlock(format: .org, text: unknown.text, span: unknown.span))
                return (block, [])
        }
    }

    /// The document ID and metadata from the file-level property drawer and the document
    /// keywords, in source order, so a later entry with the same lowercased key wins.
    func orgDocumentHeader(_ nodes: [OrgNode]) -> (id: String?, metadata: Metadata, diagnostics: [Diagnostic]) {
        var fields: [String: String] = [:]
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
            }
        }
        return (identity.id, Metadata(fields: fields), identity.diagnostics)
    }

    /// `block` with `name` as its `#+NAME:` label, for the blocks that can carry one.
    func named(_ block: Block, _ name: String?) -> Block {
        switch block {
            case .paragraph(var paragraph):
                paragraph.name = name
                return .paragraph(paragraph)
            case .list(var list):
                list.name = name
                return .list(list)
            case .codeBlock(var codeBlock):
                codeBlock.name = name
                return .codeBlock(codeBlock)
            default:
                return block
        }
    }

    /// The `#+NAME:` value among keywords attached to the next element.
    static func attachedName(_ node: OrgNode) -> String? {
        guard case .keyword(let keyword) = node, keyword.isAttachedToNextElement == true, keyword.key.uppercased() == "NAME" else {
            return nil
        }
        return keyword.value
    }

    private static func isIDProperty(_ property: OrgProperty) -> Bool {
        return property.name.uppercased() == "ID"
    }

    private static func idCandidates(in drawer: OrgPropertyDrawer?) -> [(value: String?, span: SourceSpan?)] {
        let properties = drawer?.properties ?? []
        return properties.filter(Self.isIDProperty).map { ($0.value, $0.valueSpan ?? $0.span) }
    }

    func normalizeOrgInlines(_ inlines: [OrgInline]) -> [Inline] {
        return inlines.map(self.normalizeOrgInline)
    }

    private func normalizeOrgInline(_ inline: OrgInline) -> Inline {
        switch inline {
            case .text(let text):
                return .text(self.normalizeLineEndings(text.text))

            case .link(let link):
                // An empty `label` means the source had no description — do not
                // synthesize `[.text(target)]`; falling back to the destination
                // is a presentation decision for the style layer, not the parser.
                return .link(
                    Link(
                        destination: self.resolveURL(link.target),
                        rawDestination: link.target,
                        label: self.normalizeOrgInlines(link.label),
                        address: self.orgLinkAddress(link.target),
                        span: link.span,
                        destinationSpan: link.targetSpan
                    ))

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
