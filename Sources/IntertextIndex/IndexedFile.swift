import IntertextCore

/// What the index keeps of one file: its summary, the IDs it claims, its anchors, and its links.
struct IndexedFile: Sendable, Equatable {
    var summary: DocumentSummary
    /// Heading IDs in document order, and each one's heading span at the same position.
    var headingIDs: [String]
    var headingIDSpans: [SourceSpan?]
    /// Fragment IDs of paragraphs, lists, list items, and code blocks, in document order, and
    /// each one's block span at the same position.
    var fragmentIDs: [String]
    var fragmentIDSpans: [SourceSpan?]
    /// Every anchor the file offers, first occurrence winning, mapped into `anchorSpans`.
    var anchors: [Anchor: Int]
    var anchorSpans: [SourceSpan?]
    /// The file's links that have an address and a destination span, in document order, not
    /// yet resolved: every target is `.unresolved(.notFound)` until the index resolves it.
    var links: [DocumentLink]

    init(file: FileKey, document: Document) {
        self.summary = DocumentSummary(file: file, id: document.id.map(DocumentID.init(rawValue:)))
        self.headingIDs = []
        self.headingIDSpans = []
        self.fragmentIDs = []
        self.fragmentIDSpans = []
        self.anchors = [:]
        self.anchorSpans = []
        self.links = []

        var headings: [(text: String, heading: Heading)] = []
        self.collect(document.blocks, in: file, headings: &headings)

        for (slug, entry) in zip(HeadingSlug.uniqueSlugs(for: headings.map(\.text)), headings) {
            let span = entry.heading.span
            self.addAnchor(.slug(slug), span: span)
            self.addAnchor(.headingTitle(entry.text), span: span)
            if let customID = entry.heading.customID {
                self.addAnchor(.customID(customID), span: span)
            }
            if let id = entry.heading.id {
                self.headingIDs.append(id)
                self.headingIDSpans.append(span)
            }
        }
        self.summary.title = document.metadata.fields["title"] ?? headings.first?.text
    }

    private mutating func addAnchor(_ anchor: Anchor, span: SourceSpan?) {
        if self.anchors[anchor] == nil {
            self.anchors[anchor] = self.anchorSpans.count
            self.anchorSpans.append(span)
        }
    }

    private mutating func collect(_ blocks: [Block], in file: FileKey, headings: inout [(text: String, heading: Heading)]) -> Void {
        for block in blocks {
            switch block {
                case .heading(let heading):
                    headings.append((heading.title.plainText, heading))
                    self.collect(heading.title, in: file)
                case .paragraph(let paragraph):
                    self.addName(paragraph.name, span: paragraph.span)
                    self.addFragment(paragraph.id, span: paragraph.span)
                    self.collect(paragraph.inlines, in: file)
                case .list(let list):
                    self.addName(list.name, span: list.span)
                    self.addFragment(list.id, span: list.span)
                    for item in list.items {
                        self.addFragment(item.id, span: item.span)
                        self.collect(item.blocks, in: file, headings: &headings)
                    }
                case .codeBlock(let codeBlock):
                    self.addName(codeBlock.name, span: codeBlock.span)
                    self.addFragment(codeBlock.id, span: codeBlock.span)
                case .transclusion(let transclusion):
                    self.addLink(transclusion.link, kind: .transclusion, in: file)
                case .quote(let blocks):
                    self.collect(blocks, in: file, headings: &headings)
                case .table(let table):
                    for cell in table.rows.flatMap(\.cells) {
                        self.collect(cell.inlines, in: file)
                    }
                case .thematicBreak:
                    continue
                case .verbatim:
                    continue
                case .raw:
                    continue
            }
        }
    }

    /// Only links the `Normalizer` produced carry both an address and a destination span;
    /// hand-built links without them can't be resolved or rewritten, so they aren't indexed.
    private mutating func addLink(_ link: Link, kind: LinkKind, in file: FileKey) -> Void {
        guard let address = link.address, let destinationSpan = link.destinationSpan else {
            return
        }
        self.links.append(
            DocumentLink(
                source: file,
                address: address,
                rawDestination: link.rawDestination,
                target: .unresolved(.notFound),
                kind: kind,
                label: link.label.isEmpty == true ? nil : link.label.plainText,
                span: link.span,
                destinationSpan: destinationSpan
            ))
    }

    private mutating func addFragment(_ id: String?, span: SourceSpan?) -> Void {
        if let id {
            self.fragmentIDs.append(id)
            self.fragmentIDSpans.append(span)
        }
    }

    private mutating func addName(_ name: String?, span: SourceSpan?) -> Void {
        if let name {
            self.addAnchor(.name(name), span: span)
        }
    }

    private mutating func collect(_ inlines: [Inline], in file: FileKey) -> Void {
        for inline in inlines {
            switch inline {
                case .link(let link):
                    self.addLink(link, kind: .link, in: file)
                case .emphasis(let children):
                    self.collect(children, in: file)
                case .strong(let children):
                    self.collect(children, in: file)
                case .underline(let children):
                    self.collect(children, in: file)
                case .strikethrough(let children):
                    self.collect(children, in: file)
                default:
                    continue
            }
        }
    }
}
