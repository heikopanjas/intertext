import IntertextCore

/// The excerpt display mode: content shortened to a number of grapheme clusters of visible text.
///
/// Code and plain text keep their exact layout: they are cut only at line ends, so an excerpt
/// never splits a line or touches its whitespace, and the line that exhausts the budget is
/// kept whole.
extension Workspace {
    /// `blocks` and their nested expansions shortened for `mode`. Only `.excerpt` shortens:
    /// with a length, visible text is cut after that many grapheme clusters, counting nested
    /// expansions where they appear; without one, only the first block is kept.
    static func excerpt(_ blocks: [Block], nested: [TransclusionExpansion], mode: TransclusionDisplayMode) -> (blocks: [Block], nested: [TransclusionExpansion]) {
        guard case .excerpt(let maxLength) = mode else {
            return (blocks, nested)
        }
        guard let maxLength else {
            let first = Array(blocks.prefix(1))
            return (first, Array(nested.prefix(Self.transclusions(in: first).count)))
        }
        var budget = maxLength
        var remaining = ArraySlice(nested)
        var kept: [TransclusionExpansion] = []
        let shortened = Self.truncated(blocks, budget: &budget, nested: &remaining, kept: &kept)
        return (shortened, kept)
    }

    /// Keeps blocks while budget remains; the block that exhausts it is cut where it can be.
    /// Each transclusion block consumes the next nested expansion, shortened with the same
    /// budget.
    private static func truncated(
        _ blocks: [Block],
        budget: inout Int,
        nested: inout ArraySlice<TransclusionExpansion>,
        kept: inout [TransclusionExpansion]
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
                        item.blocks = Self.truncated(item.blocks, budget: &budget, nested: &nested, kept: &kept)
                        items.append(item)
                    }
                    Self.dropExpansions(for: list.items.dropFirst(items.count).flatMap(\.blocks), from: &nested)
                    list.items = items
                    result.append(.list(list))
                case .quote(let quoted):
                    result.append(.quote(Self.truncated(quoted, budget: &budget, nested: &nested, kept: &kept)))
                case .transclusion:
                    var expansion = nested.removeFirst()
                    var inner = ArraySlice(expansion.nested)
                    var innerKept: [TransclusionExpansion] = []
                    expansion.blocks = Self.truncated(expansion.blocks, budget: &budget, nested: &inner, kept: &innerKept)
                    expansion.nested = innerKept
                    kept.append(expansion)
                    result.append(block)
                case .table(let table):
                    budget -= table.rows.flatMap(\.cells).reduce(0) { $0 + $1.inlines.plainText.count }
                    result.append(block)
                default:
                    result.append(block)
            }
        }
        Self.dropExpansions(for: Array(blocks.dropFirst(result.count)), from: &nested)
        return result
    }

    /// Expansions whose transclusion blocks were cut away aren't shown either; dropping them
    /// keeps the remaining expansions aligned with their blocks.
    private static func dropExpansions(for blocks: [Block], from nested: inout ArraySlice<TransclusionExpansion>) -> Void {
        nested.removeFirst(Self.transclusions(in: blocks).count)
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
