import IntertextCore
import IntertextIndex
import Testing

@testable import IntertextWorkspace

/// Applies the edits of a plan as a host does.
enum EditFixture {

    /// `sources` with every edit applied, each file's from the end backwards, so the earlier
    /// ranges stay valid. Fails the test for an edit of a file that isn't there, and for one
    /// that doesn't fit its file.
    static func applying(_ edits: [FileEdit], to sources: [FileKey: String]) throws -> [FileKey: String] {
        var edited = sources
        for edit in edits.sorted(by: { $0.edit.range.start.utf8Offset > $1.edit.range.start.utf8Offset }) {
            let source = try #require(edited[edit.file], "no source for \(edit.file.path)")
            let result: String = try #require(edit.edit.applied(to: source), "the edit doesn't fit \(edit.file.path)")
            edited[edit.file] = result
        }
        return edited
    }
}
