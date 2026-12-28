import IntertextCore
import IntertextStyle

/// Flattens a styled document into presentation blocks.
struct PresentationBuilder {
    let theme: Theme
    let transclusions: (TransclusionBlock) -> [Block]
    private(set) var blocks: [PresentationBlock] = []

    init(theme: Theme, transclusions: @escaping (TransclusionBlock) -> [Block]) {
        self.theme = theme
        self.transclusions = transclusions
    }

    mutating func add(_ blocks: [Block], styles: [StyledBlock], origins: [BlockOrigin], containers: [PresentationContainer], isGenerated: Bool) -> Void {
        for (index, (block, style)) in zip(blocks, styles).enumerated() {
            let origin = index < origins.count ? origins[index] : BlockOrigin()
            self.add(block, style: style, origin: origin, containers: containers, isGenerated: isGenerated)
        }
    }

    /// `leadingMarkup` is where hidden markup before the block starts, such as a list item's
    /// checkbox; the block's source reaches back to it, so a caret there snaps into the block.
    private mutating func add(
        _ block: Block,
        style: StyledBlock,
        origin: BlockOrigin,
        containers: [PresentationContainer],
        isGenerated: Bool,
        leadingMarkup: Int? = nil
    ) -> Void {
        let source = isGenerated == true ? nil : block.span.map { min($0.start.utf8Offset, leadingMarkup ?? $0.start.utf8Offset) ..< $0.end.utf8Offset }
        func leaf(_ kind: PresentationBlockKind, runs: [PresentationRun] = []) -> PresentationBlock {
            return PresentationBlock(
                kind: kind, containers: containers, textStyle: style.textStyle, blockStyle: style.blockStyle, runs: runs, source: source, isGenerated: isGenerated)
        }
        switch block {
            case .heading(let heading):
                let runs = Self.runs(heading.title, styles: style.inlines, origins: origin.inlines, decorations: [])
                self.blocks.append(leaf(.heading(level: heading.level, todoKeyword: heading.todoKeyword, tags: heading.tags), runs: runs))
            case .paragraph(let paragraph):
                self.blocks.append(leaf(.paragraph, runs: Self.runs(paragraph.inlines, styles: style.inlines, origins: origin.inlines, decorations: [])))
            case .list(let list):
                self.addList(list, style: style, origin: origin, containers: containers, isGenerated: isGenerated)
            case .codeBlock(let code):
                let run = PresentationRun(text: code.text, textStyle: style.textStyle, origins: origin.text)
                self.blocks.append(leaf(.codeBlock(language: code.language), runs: [run]))
            case .quote(let children):
                self.add(children, styles: style.children, origins: origin.children, containers: containers + [.quote], isGenerated: isGenerated)
            case .table(let table):
                var runs: [PresentationRun] = []
                var rows: [PresentationTableRow] = []
                for (index, (row, rowStyle)) in zip(table.rows, style.children).enumerated() {
                    guard case .cells(let cells) = row.content else {
                        rows.append(.rule)
                        continue
                    }
                    // A document built by hand has no origins.
                    let cellOrigins = index < origin.children.count ? origin.children[index].children : []
                    var counts: [Int] = []
                    for (column, (cell, cellStyle)) in zip(cells, rowStyle.children).enumerated() {
                        let origins = column < cellOrigins.count ? cellOrigins[column].inlines : []
                        let cellRuns = Self.runs(cell.inlines, styles: cellStyle.inlines, origins: origins, decorations: [])
                        counts.append(cellRuns.count)
                        runs += cellRuns
                    }
                    rows.append(.cells(runCounts: counts))
                }
                self.blocks.append(leaf(.table(rows: rows), runs: runs))
            case .thematicBreak:
                self.blocks.append(leaf(.thematicBreak))
            case .transclusion(let transclusion):
                let link = RunDecoration.link(destination: transclusion.link.rawDestination, address: transclusion.link.address)
                self.blocks.append(leaf(.transclusion, runs: Self.runs(transclusion.link.label, styles: style.inlines, origins: origin.inlines, decorations: [link])))
                // A transclusion inside transcluded content belongs to the target's file, so
                // the showing document can't resolve it; expanding it here could also recurse
                // without end. It shows as its link line only.
                if isGenerated == false {
                    let content = Document(blocks: self.transclusions(transclusion))
                    self.add(content.blocks, styles: self.theme.resolve(content).blocks, origins: [], containers: containers + [.transclusion], isGenerated: true)
                }
            case .verbatim(let verbatim):
                let run = PresentationRun(text: verbatim.text, textStyle: style.textStyle, origins: origin.text)
                self.blocks.append(leaf(.verbatim, runs: [run]))
            case .raw(let raw):
                let run = PresentationRun(text: raw.text, textStyle: style.textStyle, decorations: [.raw], origins: origin.text)
                self.blocks.append(leaf(.raw, runs: [run]))
        }
    }

    /// Each item's blocks, inside a list item container; an empty item becomes an empty
    /// paragraph, so its marker still shows.
    private mutating func addList(_ list: ListBlock, style: StyledBlock, origin: BlockOrigin, containers: [PresentationContainer], isGenerated: Bool) -> Void {
        for (index, (item, itemStyle)) in zip(list.items, style.children).enumerated() {
            let itemOrigin = index < origin.children.count ? origin.children[index] : BlockOrigin()
            guard item.blocks.isEmpty == false else {
                let marker = PresentationContainer.listItem(kind: list.kind, index: index, isFirstBlock: true, checkbox: item.checkbox)
                let source = isGenerated == true ? nil : item.span.map { $0.start.utf8Offset ..< $0.end.utf8Offset }
                self.blocks.append(PresentationBlock(kind: .paragraph, containers: containers + [marker], textStyle: itemStyle.textStyle, source: source, isGenerated: isGenerated))
                continue
            }
            for (blockIndex, (block, blockStyle)) in zip(item.blocks, itemStyle.children).enumerated() {
                let marker = PresentationContainer.listItem(kind: list.kind, index: index, isFirstBlock: blockIndex == 0, checkbox: item.checkbox)
                let blockOrigin = blockIndex < itemOrigin.children.count ? itemOrigin.children[blockIndex] : BlockOrigin()
                let leadingMarkup = blockIndex == 0 ? [item.checkboxSpan, item.progress?.span].compactMap { $0?.start.utf8Offset }.min() : nil
                self.add(block, style: blockStyle, origin: blockOrigin, containers: containers + [marker], isGenerated: isGenerated, leadingMarkup: leadingMarkup)
            }
        }
    }

    /// One run per text, code, line break, or raw inline, carrying the decorations of the
    /// links and images around it.
    private static func runs(_ inlines: [Inline], styles: [StyledInline], origins: [InlineOrigin], decorations: [RunDecoration]) -> [PresentationRun] {
        var runs: [PresentationRun] = []
        for (index, (inline, style)) in zip(inlines, styles).enumerated() {
            let origin = index < origins.count ? origins[index] : InlineOrigin()
            switch inline {
                case .text(let text):
                    runs.append(PresentationRun(text: text, textStyle: style.textStyle, decorations: decorations, origins: origin.text))
                case .code(let text):
                    runs.append(PresentationRun(text: text, textStyle: style.textStyle, decorations: decorations + [.code], origins: origin.text))
                case .emphasis(let children):
                    runs += Self.runs(children, styles: style.children, origins: origin.children, decorations: decorations)
                case .strong(let children):
                    runs += Self.runs(children, styles: style.children, origins: origin.children, decorations: decorations)
                case .underline(let children):
                    runs += Self.runs(children, styles: style.children, origins: origin.children, decorations: decorations)
                case .strikethrough(let children):
                    runs += Self.runs(children, styles: style.children, origins: origin.children, decorations: decorations)
                case .link(let link):
                    let decoration = RunDecoration.link(destination: link.rawDestination, address: link.address)
                    runs += Self.runs(link.label, styles: style.children, origins: origin.children, decorations: decorations + [decoration])
                case .image(let image):
                    runs += Self.runs(image.altText, styles: style.children, origins: origin.children, decorations: decorations + [.image(source: image.rawSource)])
                case .lineBreak(let span):
                    let origins = span.map { [TextOrigin(text: 0 ..< 1, source: $0.start.utf8Offset ..< $0.end.utf8Offset)] } ?? []
                    runs.append(PresentationRun(text: "\n", textStyle: style.textStyle, decorations: decorations, origins: origins))
                case .raw(let raw):
                    runs.append(PresentationRun(text: raw.text, textStyle: style.textStyle, decorations: decorations + [.raw], origins: origin.text))
            }
        }
        return runs
    }
}
