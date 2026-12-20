import IntertextCore
import Testing

@testable import IntertextIndex

/// The index's central guarantee: any sequence of updates and removals leaves it equal to an
/// index built from scratch over the final files.
struct IncrementalIndexTests {

    /// A small deterministic generator, so a failing sequence reproduces from its seed.
    private struct Generator: RandomNumberGenerator {
        var state: UInt64

        mutating func next() -> UInt64 {
            self.state = self.state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return self.state
        }
    }

    private static let files: [FileKey] = [
        IndexFixtures.key("a.md"),
        IndexFixtures.key("dir/b.md"),
        IndexFixtures.key("dir/c.org"),
        IndexFixtures.key("d.md", root: "other")
    ]

    /// Contents that link each other by path, ID, and anchor, claim overlapping IDs, and break.
    private static let contents: [String: [String]] = [
        "md": [
            "---\nid: shared\n---\n# Intro <!-- id: h1 -->\n[b](dir/b.md) [c](dir/c.org) [x](id:shared)\n",
            "---\nid: b-id\n---\n# Intro\n[a](../a.md#intro) [h](id:h1) [missing](nope.md)\n",
            "# Plain <!-- id: shared -->\n[up](../a.md) [d](id:d-id) [self](#plain)\n",
            "---\nid: d-id\n---\nno links\n"
        ],
        "org": [
            ":PROPERTIES:\n:ID: c-id\n:END:\n* Intro\n[[file:../a.md]] [[id:b-id]] [[*Intro]]\n",
            "* Other\n:PROPERTIES:\n:ID: h1\n:END:\n[[./b.md]] [[id:shared]]\n",
            "#+NAME: rules\nJust a [[../a.md::rules]] link.\n"
        ]
    ]

    private static func randomContent(for file: FileKey, using generator: inout Generator) -> String {
        let pool = Self.contents[file.path.hasSuffix(".org") == true ? "org" : "md", default: []]
        return pool[Int.random(in: 0 ..< pool.count, using: &generator)]
    }

    private static func rebuilt(_ current: [FileKey: String], order: [FileKey]) -> DocumentIndex {
        var index = DocumentIndex()
        for file in order {
            if let source = current[file] {
                index.update(file: file, document: IndexFixtures.document(file, source))
            }
        }
        return index
    }

    @Test(arguments: 0 ..< 200)
    func randomSequencesMatchAFullRebuild(seed: Int) {
        var generator = Generator(state: UInt64(seed) &+ 1)
        var index = DocumentIndex()
        var current: [FileKey: String] = [:]
        for _ in 0 ..< 12 {
            let file = Self.files[Int.random(in: 0 ..< Self.files.count, using: &generator)]
            if Int.random(in: 0 ..< 4, using: &generator) == 0 {
                index.remove(file: file)
                current[file] = nil
            }
            else {
                let source = Self.randomContent(for: file, using: &generator)
                index.update(file: file, document: IndexFixtures.document(file, source))
                current[file] = source
            }
        }
        #expect(index == Self.rebuilt(current, order: Self.files))
        #expect(index == Self.rebuilt(current, order: Self.files.reversed()))
    }

    @Test
    func removingADuplicateRestoresResolution() {
        let a = Self.files[0]
        let copy = IndexFixtures.key("copy.md")
        let reader = IndexFixtures.key("reader.md")
        var index = IndexFixtures.index([(a, "---\nid: x\n---\n"), (reader, "[a](id:x)\n")])
        let resolved = index.links(from: reader)[0].target
        index.update(file: copy, document: IndexFixtures.document(copy, "---\nid: x\n---\n"))
        #expect(index.links(from: reader)[0].target == .unresolved(.ambiguousID))
        index.remove(file: copy)
        #expect(index.links(from: reader)[0].target == resolved)
    }

    @Test
    func removingAnUnindexedFileChangesNothing() {
        var index = IndexFixtures.index([(Self.files[0], "# A\n")])
        let before = index
        index.remove(file: IndexFixtures.key("never.md"))
        #expect(index == before)
    }
}
