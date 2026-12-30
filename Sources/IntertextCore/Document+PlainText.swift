extension Document {
    /// The text a reader sees, one block per line in document order: heading titles,
    /// paragraphs, list item contents, quotes, table rows with tabs between cells,
    /// transclusion labels, and the bodies of code and verbatim blocks. Raw blocks and
    /// thematic breaks are left out, as is metadata, the title included; blocks without text
    /// leave no empty line.
    public var plainText: String {
        return Self.lines(of: self.blocks).joined(separator: "\n")
    }

    private static func lines(of blocks: [Block]) -> [String] {
        return blocks.flatMap { block -> [String] in
            switch block {
                case .heading(let heading):
                    return [heading.title.plainText]
                case .paragraph(let paragraph):
                    return [paragraph.inlines.plainText]
                case .list(let list):
                    return list.items.flatMap { Self.lines(of: $0.blocks) }
                case .codeBlock(let code):
                    return [Self.withoutFinalNewline(code.text)]
                case .quote(let children):
                    return Self.lines(of: children)
                case .table(let table):
                    return table.rows.map { $0.cells.map(\.inlines.plainText).joined(separator: "\t") }
                case .transclusion(let transclusion):
                    return [transclusion.link.label.plainText]
                case .verbatim(let verbatim):
                    return [Self.withoutFinalNewline(verbatim.text)]
                case .thematicBreak:
                    return []
                case .raw:
                    return []
            }
        }
        .filter { $0.isEmpty == false }
    }

    /// `text` without its last line terminator, whichever kind it is. A CRLF is one character.
    private static func withoutFinalNewline(_ text: String) -> String {
        return text.last?.isLineTerminator == true ? String(text.dropLast()) : text
    }
}
