import IntertextCore
import Testing

/// Checks that a normalization result's origins mirror its document and point at the source
/// bytes each text came from.
struct OriginVerifier {
    let source: [UInt8]

    init(_ source: String) {
        self.source = Array(source.utf8)
    }

    func verify(_ blocks: [Block], _ origins: [BlockOrigin]) {
        #expect(blocks.count == origins.count)
        for (block, origin) in zip(blocks, origins) {
            self.verify(block, origin)
        }
    }

    private func verify(_ block: Block, _ origin: BlockOrigin) {
        #expect(origin.span == block.span)
        switch block {
            case .heading(let heading):
                self.verify(heading.title, origin.inlines)
            case .paragraph(let paragraph):
                self.verify(paragraph.inlines, origin.inlines)
            case .list(let list):
                #expect(list.items.count == origin.children.count)
                for (item, itemOrigin) in zip(list.items, origin.children) {
                    #expect(itemOrigin.span == item.span)
                    self.verify(item.blocks, itemOrigin.children)
                }
            case .table(let table):
                #expect(table.rows.count == origin.children.count)
                for (row, rowOrigin) in zip(table.rows, origin.children) {
                    #expect(rowOrigin.span == row.span)
                    #expect(row.cells.count == rowOrigin.children.count)
                    for (cell, cellOrigin) in zip(row.cells, rowOrigin.children) {
                        #expect(cellOrigin.span == cell.span)
                        self.verify(cell.inlines, cellOrigin.inlines)
                    }
                }
            case .codeBlock(let code):
                self.verify(text: code.text, origin.text)
            case .verbatim(let verbatim):
                self.verify(text: verbatim.text, origin.text)
            case .raw(let raw):
                self.verify(text: raw.text, origin.text)
            case .transclusion(let transclusion):
                self.verify(transclusion.link.label, origin.inlines)
            default:
                Issue.record("unexpected block \(block)")
        }
    }

    private func verify(_ inlines: [Inline], _ origins: [InlineOrigin]) {
        #expect(inlines.count == origins.count)
        for (inline, origin) in zip(inlines, origins) {
            switch inline {
                case .text(let text):
                    self.verify(text: text, origin.text)
                case .code(let text):
                    self.verify(text: text, origin.text)
                case .raw(let raw):
                    self.verify(text: raw.text, origin.text)
                case .emphasis(let children), .strong(let children), .underline(let children), .strikethrough(let children):
                    self.verify(children, origin.children)
                case .link(let link):
                    self.verify(link.label, origin.children)
                default:
                    Issue.record("unexpected inline \(inline)")
            }
        }
    }

    /// The origins tile `text`, and each one covers the same bytes in the source, apart from
    /// line terminators normalized to LF; verbatim text keeps even those.
    private func verify(text: String, _ origins: [TextOrigin]) {
        let bytes = Array(text.utf8)
        var expected = 0
        for origin in origins {
            #expect(origin.text.lowerBound == expected)
            expected = origin.text.upperBound
            let normalized = Array(bytes[origin.text])
            let original = Array(self.source[origin.source])
            if origin.mapsEveryOffset == true {
                #expect(normalized.count == original.count)
                #expect(zip(normalized, original).allSatisfy { $0 == $1 || ($0 == 0x0A && $1 == 0x0D) })
            }
            else {
                #expect(normalized == [0x0A])
                #expect(original == [0x0D, 0x0A])
            }
        }
        #expect(expected == bytes.count)
    }
}
