import IntertextCore
import Testing

@testable import IntertextOrg

/// The expected rows and cells are those of org-element, org 9.8.7.
struct OrgTableTests {
    private func nodes(_ source: String) -> [OrgNode] {
        return OrgBlockParser(configuration: .default).parse(source)
    }

    private func table(_ source: String) throws -> OrgTable {
        guard case .table(let table)? = self.nodes(source).first else {
            throw NoTable()
        }
        return table
    }

    private struct NoTable: Error {}

    /// The source of each row's cells; nil for a rule.
    private func cells(_ table: OrgTable, in source: String) -> [[String]?] {
        return table.rows.map { row in
            guard case .cells(let cells) = row.content else {
                return nil
            }
            return cells.map { String(source.substring(in: $0.span) ?? "?") }
        }
    }

    @Test(arguments: [
        ("| a | b |\n|---+---|\n| 1 | 2 |\n", [["a", "b"], nil, ["1", "2"]]), ("| a | b", [["a", "b"]]), ("|", [[]]), ("||", [[""]]), ("| |", [[""]]),
        ("|  x|y  |  \r\n", [["x", "y"]]), ("|-5 | x |", [nil]), ("|- x |", [nil]), ("| a |||", [["a", "", ""]]), ("\t| tab\t|", [["tab"]]),
        ("  | in | dented |\n| out | x |", [["in", "dented"], ["out", "x"]]), ("| a \\vert b | =c|d= |", [["a \\vert b", "=c", "d="]]), ("| é 🥛 | ü |", [["é 🥛", "ü"]])
    ])
    func rowsAndCellsAreThoseOfOrg(source: String, cells: [[String]?]) throws {
        let table = try self.table(source)
        #expect(self.cells(table, in: source) == cells)
        #expect(table.fullSpan.end.utf8Offset == source.utf8.count)
    }

    @Test
    func cellsHaveInlines() throws {
        let table = try self.table("| *a* b | [[x][l]] | |")
        guard case .cells(let cells) = table.rows[0].content else {
            Issue.record("expected cells")
            return
        }
        #expect(cells.map(\.inlines.count) == [2, 1, 0])
        guard case .emphasis(let bold) = cells[0].inlines[0], case .link(let link) = cells[1].inlines[0] else {
            Issue.record("expected emphasis and a link")
            return
        }
        #expect(bold.span == SourceSpan(start: SourceLocation(utf8Offset: 2, line: 1, column: 3), end: SourceLocation(utf8Offset: 5, line: 1, column: 6)))
        #expect(link.target == "x")
    }

    @Test
    func aTableEndsAParagraphAndBlankLinesEndIt() {
        let kinds = self.nodes("text\n| a |\ntext\n\n| b |\n\n| c |\n#+TBLFM: $1=2\n").map { node -> String in
            switch node {
                case .paragraph:
                    return "paragraph"
                case .table:
                    return "table"
                case .blank:
                    return "blank"
                case .keyword:
                    return "keyword"
                default:
                    return "other"
            }
        }
        #expect(kinds == ["paragraph", "table", "paragraph", "blank", "table", "blank", "table", "keyword"])
    }

    @Test
    func aListItemHoldsTheTableIndentedLikeItsText() throws {
        let source = "- item\n  | a | b |\n  |---+---|\n  more\n- next\n  | c |\n| d |\n"
        let nodes = self.nodes(source)
        guard case .list(let list)? = nodes.first, case .table(let last)? = nodes.last else {
            Issue.record("expected a list and a table")
            return
        }
        #expect(nodes.count == 2)
        #expect(self.cells(last, in: source) == [["d"]])
        guard case .table(let table) = list.items[0].blocks[1], case .table(let second) = list.items[1].blocks[1] else {
            Issue.record("expected tables in the items")
            return
        }
        #expect(list.items.map(\.blocks.count) == [3, 2])
        #expect(self.cells(table, in: source) == [["a", "b"], nil])
        #expect(self.cells(second, in: source) == [["c"]])
    }
}
