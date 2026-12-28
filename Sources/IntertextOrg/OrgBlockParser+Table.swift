import IntertextCore

/// Tables, read as org-element does (checked against org 9.8.7).
extension OrgBlockParser {
    /// Whether `line` belongs to a table: it starts with `|`, after spaces or tabs.
    static func isTableLine(_ line: SourceLine) -> Bool {
        return line.text.drop(while: Self.isCellSpace).first == "|"
    }

    /// The table starting at `firstLine`, the reader's current line, which is a table line. This function advances the
    /// reader past every table line after it that is indented by at least `indentation` spaces.
    static func parseTable(_ firstLine: SourceLine, indentation: Int = 0, _ reader: inout LineReader) -> OrgTable {
        reader.advance()
        var rows = [Self.tableRow(firstLine)]
        var lastLine = firstLine
        while let line = reader.peek(), Self.isTableLine(line) == true, line.leadingSpaceCount >= indentation {
            rows.append(Self.tableRow(line))
            lastLine = line
            reader.advance()
        }
        return OrgTable(
            rows: rows, span: SourceSpan(start: firstLine.span.start, end: lastLine.span.end),
            fullSpan: SourceSpan(start: firstLine.fullSpan.start, end: lastLine.fullSpan.end))
    }

    private static func tableRow(_ line: SourceLine) -> OrgTableRow {
        var scanner = SourceScanner(line.text, startingAt: line.span.start)
        scanner.advance(while: Self.isCellSpace)
        scanner.advance()
        guard scanner.current != "-" else {
            return OrgTableRow(content: .rule, span: line.span, fullSpan: line.fullSpan)
        }
        var cells: [OrgTableCell] = []
        scanner.advance(while: Self.isCellSpace)
        while scanner.isAtEnd == false {
            cells.append(Self.tableCell(&scanner))
            scanner.advance()
            scanner.advance(while: Self.isCellSpace)
        }
        return OrgTableRow(content: .cells(cells), span: line.span, fullSpan: line.fullSpan)
    }

    /// The cell whose content starts at `scanner`, which this function advances to the bar or line end after it.
    private static func tableCell(_ scanner: inout SourceScanner) -> OrgTableCell {
        let start = scanner.location
        var end = scanner
        let text = scanner.advance { $0 != "|" }
        let content = text.prefix(text.count - text.reversed().prefix(while: Self.isCellSpace).count)
        for _ in content {
            end.advance()
        }
        return OrgTableCell(inlines: OrgInlineParser.parse(content, startingAt: start), span: SourceSpan(start: start, end: end.location))
    }

    private static func isCellSpace(_ character: Character) -> Bool {
        return character == " " || character == "\t"
    }
}
