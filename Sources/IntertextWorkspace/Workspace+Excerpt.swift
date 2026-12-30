import IntertextCore

/// The excerpt display mode: content shortened to a number of grapheme clusters of visible text.
///
/// Code and plain text keep their exact layout: they are cut only at line ends, so an excerpt
/// never splits a line or touches its whitespace, and the line that exhausts the budget is
/// kept whole. Everything else, tables included, is cut inside its text.
extension Workspace {
    /// The budget of content that isn't shortened. It never runs out.
    static let unlimited = Int.max

    /// `blocks` with visible text cut once `budget`, a number of grapheme clusters, is used up,
    /// counting expansions of nested transclusions where they appear.
    /// - Parameters:
    ///   - blocks: The blocks to shorten.
    ///   - budget: What is left; reduced by what is kept. Whole lines can take it below zero.
    ///   - expand: Expands a nested transclusion within the budget. It is called only for
    ///     transclusions the excerpt gets to, so nothing is read and parsed to be thrown away.
    /// - Returns: The blocks that are kept, with one expansion for each transclusion in them.
    static func truncated(
        _ blocks: [Block],
        budget: inout Int,
        expand: (TransclusionBlock, inout Int) -> TransclusionExpansion
    ) -> (blocks: [Block], nested: [TransclusionExpansion]) {
        var nested: [TransclusionExpansion] = []
        let result = Self.truncated(blocks, budget: &budget, nested: &nested, expand: expand)
        return (result, nested)
    }

    private static func truncated(
        _ blocks: [Block],
        budget: inout Int,
        nested: inout [TransclusionExpansion],
        expand: (TransclusionBlock, inout Int) -> TransclusionExpansion
    ) -> [Block] {
        var result: [Block] = []
        for block in blocks where budget > 0 {
            switch block {
                case .heading(var heading):
                    heading.title = Self.truncated(heading.title, budget: &budget)
                    result.append(.heading(heading))
                case .paragraph(var paragraph):
                    paragraph.inlines = Self.truncated(paragraph.inlines, budget: &budget)
                    result.append(.paragraph(paragraph))
                case .codeBlock(var codeBlock):
                    codeBlock.text = Self.wholeLines(codeBlock.text, budget: &budget)
                    result.append(.codeBlock(codeBlock))
                case .verbatim(var verbatim):
                    verbatim.text = Self.wholeLines(verbatim.text, budget: &budget)
                    result.append(.verbatim(verbatim))
                case .list(var list):
                    var items: [ListItem] = []
                    for var item in list.items where budget > 0 {
                        item.blocks = Self.truncated(item.blocks, budget: &budget, nested: &nested, expand: expand)
                        items.append(item)
                    }
                    list.items = items
                    result.append(.list(list))
                case .quote(let quoted):
                    result.append(.quote(Self.truncated(quoted, budget: &budget, nested: &nested, expand: expand)))
                case .transclusion(let transclusion):
                    nested.append(expand(transclusion, &budget))
                    result.append(block)
                case .table(var table):
                    table.rows = Self.truncated(table.rows, budget: &budget)
                    result.append(.table(table))
                default:
                    result.append(block)
            }
        }
        return result
    }

    /// The rows up to the cell that exhausts the budget, which is cut like other text. The
    /// cells after it in its row are kept empty, so the row still has all its columns.
    private static func truncated(_ rows: [TableRow], budget: inout Int) -> [TableRow] {
        var result: [TableRow] = []
        for var row in rows where budget > 0 {
            if case .cells(var cells) = row.content {
                for index in cells.indices {
                    cells[index].inlines = Self.truncated(cells[index].inlines, budget: &budget)
                }
                row.content = .cells(cells)
            }
            result.append(row)
        }
        return result
    }

    /// The lines of `text`, with their terminators, while budget remains; each line costs its
    /// grapheme clusters, without the terminator.
    private static func wholeLines(_ text: String, budget: inout Int) -> String {
        var kept = ""
        for line in SourceLine.split(text) where budget > 0 {
            kept += line.text + line.terminator
            budget -= line.text.count
        }
        return kept
    }

    private static func truncated(_ text: String, budget: inout Int) -> String {
        let kept = String(text.prefix(budget))
        budget -= kept.count
        return kept
    }

    private static func truncated(_ inlines: [Inline], budget: inout Int) -> [Inline] {
        var result: [Inline] = []
        for inline in inlines where budget > 0 {
            switch inline {
                case .text(let text):
                    result.append(.text(Self.truncated(text, budget: &budget)))
                case .code(let code):
                    result.append(.code(Self.truncated(code, budget: &budget)))
                case .emphasis(let children):
                    result.append(.emphasis(Self.truncated(children, budget: &budget)))
                case .strong(let children):
                    result.append(.strong(Self.truncated(children, budget: &budget)))
                case .underline(let children):
                    result.append(.underline(Self.truncated(children, budget: &budget)))
                case .strikethrough(let children):
                    result.append(.strikethrough(Self.truncated(children, budget: &budget)))
                case .link(var link):
                    link.label = Self.truncated(link.label, budget: &budget)
                    result.append(.link(link))
                case .image(var image):
                    image.altText = Self.truncated(image.altText, budget: &budget)
                    result.append(.image(image))
                case .lineBreak:
                    budget -= 1
                    result.append(inline)
                case .raw:
                    result.append(inline)
            }
        }
        return result
    }
}
