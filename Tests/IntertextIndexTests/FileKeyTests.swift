import Testing

@testable import IntertextIndex

struct FileKeyTests {

    private let file = FileKey(root: "notes", path: "projects/intertext/design.md")

    @Test(arguments: [
        ("links.md", "projects/intertext/links.md"),
        ("./links.md", "projects/intertext/links.md"),
        ("../other.md", "projects/other.md"),
        ("../../top.md", "top.md"),
        ("/top.md", "top.md"),
        ("sub//deep/./x.md", "projects/intertext/sub/deep/x.md"),
        ("sub/", "projects/intertext/sub")
    ])
    func resolvesWithinTheRoot(linkPath: String, expected: String) {
        #expect(self.file.resolving(linkPath) == FileKey(root: "notes", path: expected))
    }

    @Test(arguments: ["../../../escape.md", "/../escape.md"])
    func leavingTheRootFails(linkPath: String) {
        #expect(self.file.resolving(linkPath) == nil)
    }

    @Test(arguments: [
        ("projects/intertext/links.md", "links.md"),
        ("projects/intertext/sub/x.md", "sub/x.md"),
        ("projects/other.md", "../other.md"),
        ("archive/old.md", "../../archive/old.md"),
        ("projects/intertext/design.md", "design.md")
    ])
    func relativePaths(target: String, expected: String) {
        #expect(self.file.relativePath(to: FileKey(root: "notes", path: target)) == expected)
    }

    @Test
    func relativePathRoundTripsThroughResolving() {
        let target = FileKey(root: "notes", path: "archive/2026/old.md")
        #expect(self.file.resolving(self.file.relativePath(to: target)) == target)
    }

    @Test
    func ordersByRootThenPath() {
        #expect(FileKey(root: "a", path: "z.md") < FileKey(root: "b", path: "a.md"))
        #expect(FileKey(root: "a", path: "a.md") < FileKey(root: "a", path: "b.md"))
        #expect((FileKey(root: "a", path: "b.md") < FileKey(root: "a", path: "a.md")) == false)
    }
}
