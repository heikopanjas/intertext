import Foundation
import IntertextHost

/// A live workspace over two roots, `notes` at `/ws/notes` and `other` at `/ws/other`, whose
/// generated IDs are `new-1`, `new-2`, … in order.
enum LiveFixture {
    static let notes = URL(fileURLWithPath: "/ws/notes")
    static let other = URL(fileURLWithPath: "/ws/other")
    static let v1 = DiskVersion("v1")
    static let v2 = DiskVersion("v2")

    static func url(_ path: String, in root: URL = Self.notes) -> URL {
        return root.appendingPathComponent(path).standardizedFileURL
    }

    static func live() -> LiveWorkspace {
        let counter = Counter()
        return LiveWorkspace(
            roots: [WorkspaceRoot(name: "notes", directory: Self.notes), WorkspaceRoot(name: "other", directory: Self.other)],
            makeID: { return "new-\(counter.next())" })
    }
}
