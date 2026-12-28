import IntertextCore
import IntertextOrg
import Testing

@testable import IntertextNormalize

struct TableNormalizationTests {
    @Test
    func tablesHaveRowsRulesAndInlines() throws {
        let source = "| *Name* | [[file:a.org][Link]] |\n|--------+--|\r\n| ü ~c~ |  |\n- item\n  | in |\n"
        let result = Normalizer().normalize(org: try OrgParser().parse(source))
        guard case .table(let table)? = result.document.blocks.first else {
            Issue.record("expected a table")
            return
        }
        #expect(table.rows.map(\.cells.count) == [2, 0, 2])
        #expect(table.rows[1].content == .rule)
        #expect(table.rows[0].cells[0].inlines == [.strong([.text("Name")])])
        #expect(table.rows[0].cells[1].inlines.plainText == "Link")
        #expect(table.rows[2].cells.map(\.inlines) == [[.text("ü "), .code("c")], []])
        #expect(result.document.plainText == "Name\tLink\nü c\t\nitem\nin")
        #expect(result.diagnostics.isEmpty == true)
        OriginVerifier(source).verify(result.document.blocks, result.origins)
    }
}
