import Testing

@testable import IntertextCore

struct SourceEditTests {

    private func location(_ offset: Int) -> IntertextCore.SourceLocation {
        return IntertextCore.SourceLocation(utf8Offset: offset, line: 1, column: offset + 1)
    }

    @Test
    func replacesARange() {
        let edit = SourceEdit(range: SourceSpan(start: self.location(4), end: self.location(9)), replacement: "b.md")
        #expect(edit.applied(to: "see a.org now") == "see b.md now")
    }

    @Test
    func emptyRangeInserts() {
        let edit = SourceEdit(range: SourceSpan(start: .start, end: .start), replacement: "---\n")
        #expect(edit.applied(to: "body") == "---\nbody")
    }

    @Test
    func rangeOutsideTheTextFails() {
        let edit = SourceEdit(range: SourceSpan(start: self.location(10), end: self.location(12)), replacement: "x")
        #expect(edit.applied(to: "short") == nil)
    }
}
