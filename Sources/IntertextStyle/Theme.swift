import IntertextCore

/// An ordered set of style rules, and the resolver that applies them to a document.
///
/// Resolution order for every element: ``TextStyle/builtInDefault``, the `.document` rule,
/// the rules of enclosing blocks outermost first, then the rules of enclosing inlines
/// outermost first. Each property takes the value of the last step that sets it, so the
/// innermost matching rule wins. Text properties inherit through these steps; block
/// properties come only from the rule matching the block itself.
public struct Theme: Sendable, Equatable {
    /// The rules in declaration order.
    public let rules: [StyleRule]

    /// Rules with the same selector merged once at construction, later declarations winning
    /// per property, so resolution needs a single lookup per element.
    private let rulesBySelector: [StyleSelector: StyleRule]

    public init(rules: [StyleRule] = []) {
        self.rules = rules
        var merged: [StyleSelector: StyleRule] = [:]
        for rule in rules {
            let earlier = merged[rule.selector] ?? StyleRule(selector: rule.selector)
            merged[rule.selector] = StyleRule(
                selector: rule.selector,
                textStyle: earlier.textStyle.merging(rule.textStyle),
                blockStyle: earlier.blockStyle.merging(rule.blockStyle)
            )
        }
        self.rulesBySelector = merged
    }

    /// Resolves complete styles for every block and inline of `document`.
    /// - Parameters:
    ///   - document: The document to style; it is not modified.
    ///   - targetKind: What each transclusion targets, which selects its `.transclusion` rule;
    ///     by default the kind its link syntax implies.
    /// - Returns: A styled tree that mirrors `document` node for node.
    public func resolve(_ document: Document, targetKind: (TransclusionBlock) -> TransclusionTargetKind = TransclusionTargetKind.spelled(by:)) -> StyledDocument {
        let styles = self.resolvedStyles(for: .document, inherited: TextStyle.builtInDefault)
        return StyledDocument(
            textStyle: styles.text,
            blockStyle: styles.block,
            blocks: self.styledBlocks(document.blocks, inherited: styles.text, listDepth: 0, targetKind: targetKind)
        )
    }

    private func resolvedStyles(for selector: StyleSelector, inherited: TextStyle) -> (text: TextStyle, block: BlockStyle) {
        guard let rule = self.rulesBySelector[selector] else {
            return (inherited, BlockStyle())
        }
        return (rule.textStyle.applied(to: inherited), rule.blockStyle.applied(to: BlockStyle()))
    }

    private func resolvedTextStyle(for selector: StyleSelector, inherited: TextStyle) -> TextStyle {
        return self.rulesBySelector[selector]?.textStyle.applied(to: inherited) ?? inherited
    }

    private func styledBlocks(_ blocks: [Block], inherited: TextStyle, listDepth: Int, targetKind: (TransclusionBlock) -> TransclusionTargetKind) -> [StyledBlock] {
        return blocks.map { self.styledBlock($0, inherited: inherited, listDepth: listDepth, targetKind: targetKind) }
    }

    private func styledBlock(_ block: Block, inherited: TextStyle, listDepth: Int, targetKind: (TransclusionBlock) -> TransclusionTargetKind) -> StyledBlock {
        switch block {
            case .heading(let heading):
                let styles = self.resolvedStyles(for: .heading(level: heading.level), inherited: inherited)
                return StyledBlock(textStyle: styles.text, blockStyle: styles.block, inlines: self.styledInlines(heading.title, inherited: styles.text))
            case .paragraph(let paragraph):
                let styles = self.resolvedStyles(for: .paragraph, inherited: inherited)
                return StyledBlock(textStyle: styles.text, blockStyle: styles.block, inlines: self.styledInlines(paragraph.inlines, inherited: styles.text))
            case .list(let list):
                let depth = listDepth + 1
                let styles = self.resolvedStyles(for: .list(depth: depth), inherited: inherited)
                // List items have no selector of their own: they inherit the list's text style
                // and, like every block, start from default block properties.
                let items = list.items.map { item in
                    return StyledBlock(
                        textStyle: styles.text, blockStyle: BlockStyle(), children: self.styledBlocks(item.blocks, inherited: styles.text, listDepth: depth, targetKind: targetKind))
                }
                return StyledBlock(textStyle: styles.text, blockStyle: styles.block, children: items)
            case .codeBlock:
                let styles = self.resolvedStyles(for: .codeBlock, inherited: inherited)
                return StyledBlock(textStyle: styles.text, blockStyle: styles.block)
            case .quote(let blocks):
                let styles = self.resolvedStyles(for: .quote, inherited: inherited)
                return StyledBlock(
                    textStyle: styles.text, blockStyle: styles.block, children: self.styledBlocks(blocks, inherited: styles.text, listDepth: listDepth, targetKind: targetKind))
            case .table(let table):
                // Rows and cells have no selector of their own and inherit the table's text style.
                let styles = self.resolvedStyles(for: .table, inherited: inherited)
                let rows = table.rows.map { row in
                    let cells = row.cells.map { cell in
                        return StyledBlock(textStyle: styles.text, blockStyle: BlockStyle(), inlines: self.styledInlines(cell.inlines, inherited: styles.text))
                    }
                    return StyledBlock(textStyle: styles.text, blockStyle: BlockStyle(), children: cells)
                }
                return StyledBlock(textStyle: styles.text, blockStyle: styles.block, children: rows)
            case .thematicBreak:
                return StyledBlock(textStyle: inherited, blockStyle: BlockStyle())
            case .transclusion(let transclusion):
                // The frame's inlines mirror the link label; the transcluded content is styled
                // separately, with the showing document's normal rules.
                let styles = self.resolvedStyles(for: .transclusion(targetKind(transclusion)), inherited: inherited)
                var blockStyle = styles.block
                if let displayMode = transclusion.displayMode {
                    blockStyle.transclusionDisplay = displayMode
                }
                return StyledBlock(textStyle: styles.text, blockStyle: blockStyle, inlines: self.styledInlines(transclusion.link.label, inherited: styles.text))
            case .verbatim:
                let styles = self.resolvedStyles(for: .verbatim, inherited: inherited)
                return StyledBlock(textStyle: styles.text, blockStyle: styles.block)
            case .raw:
                return StyledBlock(textStyle: inherited, blockStyle: BlockStyle())
        }
    }

    private func styledInlines(_ inlines: [Inline], inherited: TextStyle) -> [StyledInline] {
        return inlines.map { self.styledInline($0, inherited: inherited) }
    }

    private func styledInline(_ inline: Inline, inherited: TextStyle) -> StyledInline {
        switch inline {
            case .text:
                return StyledInline(textStyle: inherited)
            case .emphasis(let children):
                return self.styledSpan(children, selector: .emphasis, inherited: inherited)
            case .strong(let children):
                return self.styledSpan(children, selector: .strong, inherited: inherited)
            case .underline(let children):
                return self.styledSpan(children, selector: .underline, inherited: inherited)
            case .strikethrough(let children):
                return self.styledSpan(children, selector: .strikethrough, inherited: inherited)
            case .code:
                return StyledInline(textStyle: self.resolvedTextStyle(for: .inlineCode, inherited: inherited))
            case .link(let link):
                return StyledInline(textStyle: inherited, children: self.styledInlines(link.label, inherited: inherited))
            case .image(let image):
                return StyledInline(textStyle: inherited, children: self.styledInlines(image.altText, inherited: inherited))
            case .lineBreak:
                return StyledInline(textStyle: inherited)
            case .raw:
                return StyledInline(textStyle: inherited)
        }
    }

    private func styledSpan(_ children: [Inline], selector: StyleSelector, inherited: TextStyle) -> StyledInline {
        let textStyle = self.resolvedTextStyle(for: selector, inherited: inherited)
        return StyledInline(textStyle: textStyle, children: self.styledInlines(children, inherited: textStyle))
    }
}
