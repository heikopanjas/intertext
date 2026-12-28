extension Block {
    /// This block with every source position in it moved by `shift`.
    package func shifted(by shift: SourceShift) -> Block {
        switch self {
            case .heading(var heading):
                heading.title = heading.title.map { $0.shifted(by: shift) }
                heading.progress = heading.progress?.shifted(by: shift)
                heading.span = shift.apply(to: heading.span)
                return .heading(heading)
            case .paragraph(var paragraph):
                paragraph.inlines = paragraph.inlines.map { $0.shifted(by: shift) }
                paragraph.span = shift.apply(to: paragraph.span)
                return .paragraph(paragraph)
            case .list(var list):
                list.items = list.items.map { item in
                    var item = item
                    item.blocks = item.blocks.map { $0.shifted(by: shift) }
                    item.checkboxSpan = shift.apply(to: item.checkboxSpan)
                    item.progress = item.progress?.shifted(by: shift)
                    item.span = shift.apply(to: item.span)
                    return item
                }
                list.span = shift.apply(to: list.span)
                return .list(list)
            case .codeBlock(var code):
                code.span = shift.apply(to: code.span)
                return .codeBlock(code)
            case .quote(let blocks):
                return .quote(blocks.map { $0.shifted(by: shift) })
            case .table(var table):
                table.rows = table.rows.map { $0.shifted(by: shift) }
                table.span = shift.apply(to: table.span)
                return .table(table)
            case .thematicBreak(let span):
                return .thematicBreak(shift.apply(to: span))
            case .transclusion(var transclusion):
                transclusion.link = transclusion.link.shifted(by: shift)
                transclusion.span = shift.apply(to: transclusion.span)
                return .transclusion(transclusion)
            case .verbatim(var verbatim):
                verbatim.span = shift.apply(to: verbatim.span)
                return .verbatim(verbatim)
            case .raw(var raw):
                raw.span = shift.apply(to: raw.span)
                return .raw(raw)
        }
    }
}

extension TableRow {
    /// This row with every source position in it moved by `shift`.
    fileprivate func shifted(by shift: SourceShift) -> TableRow {
        guard case .cells(let cells) = self.content else {
            return TableRow(.rule, span: shift.apply(to: self.span))
        }
        let shifted = cells.map { cell in
            return TableCell(inlines: cell.inlines.map { $0.shifted(by: shift) }, span: shift.apply(to: cell.span))
        }
        return TableRow(.cells(shifted), span: shift.apply(to: self.span))
    }
}

extension ProgressCookie {
    /// This cookie with its span moved by `shift`.
    package func shifted(by shift: SourceShift) -> ProgressCookie {
        return ProgressCookie(kind: self.kind, span: shift.apply(to: self.span))
    }
}
