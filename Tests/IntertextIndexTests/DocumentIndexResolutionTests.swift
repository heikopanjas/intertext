import Foundation
import IntertextCore
import Testing

@testable import IntertextIndex

/// How every link form resolves, from real org and Markdown files.
struct DocumentIndexResolutionTests {

    private let design = IndexFixtures.key("projects/design.md")
    private let plan = IndexFixtures.key("projects/plan.org")
    private let readme = IndexFixtures.key("readme.md")

    private var index: DocumentIndex {
        return IndexFixtures.index([
            (
                self.design,
                "---\nid: design-id\n---\n# Typography <!-- id: typo-id -->\n\n## Notes\n\n## Notes\n\nSee [plan](plan.org), [up](../readme.md) and [self](#notes-1).\n"
            ),
            (
                self.plan,
                ":PROPERTIES:\n:ID: plan-id\n:END:\n#+TITLE: The Plan\n* Phase A\n:PROPERTIES:\n:CUSTOM_ID: phase-a\n:END:\n#+NAME: rules\nRule text.\n"
            ),
            (self.readme, "# Readme\n")
        ])
    }

    private func target(_ address: LinkAddress, from source: FileKey) -> LinkTarget {
        return self.index.resolve(address, from: source).target
    }

    private func ref(_ file: FileKey, _ id: String?) -> DocumentRef {
        return DocumentRef(file: file, id: id.map(DocumentID.init(rawValue:)))
    }

    @Test
    func pathsResolveToDocuments() {
        #expect(self.target(.path("plan.org", anchor: nil), from: self.design) == .document(self.ref(self.plan, "plan-id")))
        #expect(self.target(.path("/readme.md", anchor: nil), from: self.design) == .document(self.ref(self.readme, nil)))
        #expect(self.target(.path("missing.md", anchor: nil), from: self.design) == .unresolved(.notFound))
        #expect(self.target(.path("../../out.md", anchor: nil), from: self.design) == .unresolved(.outsideRoot))
    }

    @Test
    func anchorsResolveToTheFirstMatchWithItsSpan() throws {
        let slug = self.index.resolve(.path("design.md", anchor: .slug("notes-1")), from: self.design)
        #expect(slug.target == .anchor(self.ref(self.design, "design-id"), .slug("notes-1")))
        let span = try #require(slug.span)
        #expect(span.start.line == 8)

        let anchors: [Anchor] = [.headingTitle("Phase A"), .customID("phase-a"), .name("rules"), .slug("phase-a")]
        for anchor in anchors {
            #expect(self.target(.path("plan.org", anchor: anchor), from: self.design) == .anchor(self.ref(self.plan, "plan-id"), anchor))
        }
        #expect(self.target(.path("plan.org", anchor: .name("missing")), from: self.design) == .unresolved(.anchorNotFound))
        #expect(self.target(.anchor(.slug("typography")), from: self.design) == .anchor(self.ref(self.design, "design-id"), .slug("typography")))
    }

    @Test
    func anchorsInAnUnindexedSourceAreNotFound() {
        #expect(self.target(.anchor(.slug("x")), from: IndexFixtures.key("unknown.md")) == .unresolved(.notFound))
    }

    @Test
    func idsResolveToDocumentsAndHeadings() throws {
        #expect(self.target(.id("plan-id"), from: self.readme) == .document(self.ref(self.plan, "plan-id")))
        let heading = self.index.resolve(.id("typo-id"), from: self.readme)
        #expect(heading.target == .section(self.ref(self.design, "design-id"), HeadingID(rawValue: "typo-id")))
        #expect(try #require(heading.span).start.line == 4)
        #expect(self.target(.id("nobody"), from: self.readme) == .unresolved(.notFound))
    }

    @Test
    func urls() throws {
        #expect(self.target(.url("https://example.com"), from: self.readme) == .url(try #require(URL(string: "https://example.com"))))
        #expect(self.target(.url("http://[::1"), from: self.readme) == .unresolved(.invalidURL))
    }

    @Test
    func indexedLinksCarryResolutionLabelsAndSpans() {
        let links = self.index.links(from: self.design)
        #expect(
            links.map(\.target) == [
                .document(self.ref(self.plan, "plan-id")),
                .document(self.ref(self.readme, nil)),
                .anchor(self.ref(self.design, "design-id"), .slug("notes-1"))
            ])
        #expect(links.map(\.label) == ["plan", "up", "self"])
        #expect(links.map(\.rawDestination) == ["plan.org", "../readme.md", "#notes-1"])
        #expect(links.allSatisfy { $0.source == self.design && $0.kind == .link } == true)
    }

    @Test
    func summariesAndClaims() {
        let index = self.index
        #expect(index.files == [self.design, self.plan, self.readme])
        #expect(index.summary(of: self.plan) == DocumentSummary(file: self.plan, id: DocumentID(rawValue: "plan-id"), title: "The Plan"))
        #expect(index.summary(of: self.readme)?.title == "Readme")
        #expect(index.summary(of: IndexFixtures.key("none.md")) == nil)
        #expect(index.files(claimingID: "typo-id") == [self.design])
        #expect(index.files(claimingID: "nobody").isEmpty == true)
    }

    @Test
    func backlinksAndBrokenLinks() {
        var index = self.index
        let notes = IndexFixtures.key("projects/notes.md")
        index.update(file: notes, document: IndexFixtures.document(notes, "[p](plan.org) [gone](gone.md) [web](https://example.com)\n"))
        #expect(index.backlinks(to: self.plan).map(\.source) == [self.design, notes])
        #expect(index.brokenLinks.map(\.rawDestination) == ["gone.md"])
        #expect(index.backlinks(to: IndexFixtures.key("nobody.md")).isEmpty == true)
    }

    @Test
    func duplicateIDsAreAmbiguousAndWarned() throws {
        var index = self.index
        let copy = IndexFixtures.key("projects/copy.md")
        index.update(file: copy, document: IndexFixtures.document(copy, "---\nid: design-id\n---\n# Typography <!-- id: typo-id -->\n"))
        #expect(index.resolve(.id("design-id"), from: self.readme).target == .unresolved(.ambiguousID))
        #expect(index.files(claimingID: "typo-id") == [copy, self.design])

        let diagnostics = index.diagnostics(for: copy)
        #expect(diagnostics.map(\.severity) == [.warning, .warning])
        #expect(diagnostics[0].span == nil)
        #expect(try #require(diagnostics[1].span).start.line == 4)
        #expect(index.diagnostics(for: self.plan).isEmpty == true)
    }

    @Test
    func headingAndDocumentInOneFileCanCollide() {
        let file = IndexFixtures.key("self.md")
        let index = IndexFixtures.index([(file, "---\nid: same\n---\n# H <!-- id: same -->\n")])
        #expect(index.resolve(.id("same"), from: file).target == .unresolved(.ambiguousID))
    }

    @Test
    func handBuiltLinksWithoutAddressesAreNotIndexed() {
        let file = IndexFixtures.key("hand.md")
        var index = DocumentIndex()
        let link = Link(rawDestination: "x.md", label: [.text("x")])
        index.update(file: file, document: Document(blocks: [.paragraph(Paragraph(inlines: [.link(link)]))]))
        #expect(index.links(from: file).isEmpty == true)
    }

    @Test
    func linkTargetFiles() {
        let document = self.ref(self.plan, nil)
        #expect(LinkTarget.document(document).file == self.plan)
        #expect(LinkTarget.section(document, HeadingID(rawValue: "h")).file == self.plan)
        #expect(LinkTarget.anchor(document, .name("n")).file == self.plan)
        #expect(LinkTarget.fragment(document, FragmentID(rawValue: "f")).file == self.plan)
        #expect(LinkTarget.unresolved(.notFound).file == nil)
    }
}
