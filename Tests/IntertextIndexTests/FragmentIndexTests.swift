import IntertextCore
import Testing

@testable import IntertextIndex

/// Fragment IDs in the shared namespace, and transclusions in backlinks.
struct FragmentIndexTests {

    private let notes = IndexFixtures.key("notes.md")
    private let plan = IndexFixtures.key("plan.org")
    private let reader = IndexFixtures.key("reader.md")

    private var index: DocumentIndex {
        return IndexFixtures.index([
            (self.notes, "Rules. <!-- id: p1 -->\n\n- item <!-- id: i1 -->\n\n<!-- id: l1 -->\n- a\n\n<!-- id: c1 -->\n```\nx\n```\n"),
            (self.plan, "#+ATTR_INTERTEXT: :id org-p\nText.\n"),
            (self.reader, "[p](id:p1) [i](id:i1) [l](id:l1) [c](id:c1) [o](id:org-p)\n\n[T](notes.md) <!-- transclude -->\n")
        ])
    }

    @Test
    func fragmentIDsResolveWithTheirBlockSpans() throws {
        let links = self.index.links(from: self.reader)
        let fragments = links.prefix(5).map(\.target)
        #expect(
            fragments == [
                .fragment(DocumentRef(file: self.notes), FragmentID(rawValue: "p1")),
                .fragment(DocumentRef(file: self.notes), FragmentID(rawValue: "i1")),
                .fragment(DocumentRef(file: self.notes), FragmentID(rawValue: "l1")),
                .fragment(DocumentRef(file: self.notes), FragmentID(rawValue: "c1")),
                .fragment(DocumentRef(file: self.plan), FragmentID(rawValue: "org-p"))
            ])
        #expect(try #require(links[3].targetSpan).start.line == 9)
    }

    @Test
    func fragmentClaimsNameTheirFile() {
        #expect(self.index.files(claimingID: "p1") == [self.notes])
        #expect(self.index.ids.sorted() == ["c1", "i1", "l1", "org-p", "p1"])
    }

    @Test
    func transclusionsAreIndexedAsTransclusions() {
        let backlinks = self.index.backlinks(to: self.notes)
        #expect(backlinks.map(\.kind) == [.link, .link, .link, .link, .transclusion])
        #expect(backlinks.last?.label == "T")
    }

    @Test
    func duplicateFragmentIDsWarnAtTheBlock() throws {
        var index = self.index
        let copy = IndexFixtures.key("copy.md")
        index.update(file: copy, document: IndexFixtures.document(copy, "Copy. <!-- id: p1 -->\n"))
        #expect(index.resolve(.id("p1"), from: self.reader).target == .unresolved(.ambiguousID))
        #expect(try #require(index.diagnostics(for: copy).first?.span).start.line == 1)
    }
}
