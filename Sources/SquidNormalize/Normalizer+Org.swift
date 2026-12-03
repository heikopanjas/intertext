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

    /// An empty `label` means the source had no description: no `[.text(target)]` is
    /// synthesized, since falling back to the destination is a presentation decision.
    func normalizedOrgLink(_ link: OrgLink) -> Link {
        return Link(
            destination: self.resolveURL(link.target),
            rawDestination: link.target,
            label: self.normalizeOrgInlines(link.label),
            address: self.orgLinkAddress(link.target),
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

    /// The `:id` value of an `#+ATTR_SQUID:` keyword, as an ID candidate; `nil` when it has no
    /// `:id` key. A missing value makes the candidate unusable.
    static func squidIDCandidate(_ keyword: OrgKeyword) -> (value: String?, span: SourceSpan?)? {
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

    func normalizeOrgInlines(_ inlines: [OrgInline]) -> [Inline] {
        return inlines.map(self.normalizeOrgInline)
    }

    private func normalizeOrgInline(_ inline: OrgInline) -> Inline {
        switch inline {
            case .text(let text):
                return .text(self.normalizeLineEndings(text.text))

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
