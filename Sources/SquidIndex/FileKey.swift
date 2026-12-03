/// A file's identity in the index: the name of its workspace root plus its root-relative
/// path, with `/` separators and no leading slash.
///
/// A file's `DocumentID`, when it has a usable one, is separate: two files can claim the same
/// ID, and a file can have none.
public struct FileKey: Sendable, Hashable, Comparable {
    public var root: String
    public var path: String

    public init(root: String, path: String) {
        self.root = root
        self.path = path
    }

    public static func < (lhs: FileKey, rhs: FileKey) -> Bool {
        if lhs.root != rhs.root {
            return lhs.root < rhs.root
        }
        return lhs.path < rhs.path
    }

    private var directoryComponents: ArraySlice<Substring> {
        return self.path.split(separator: "/").dropLast()
    }

    /// The file a link written in this file names with `linkPath`: relative to this file's
    /// directory, or to the root when `linkPath` starts with `/`. `.` and empty segments are
    /// skipped and `..` goes up one directory. No extension is added.
    /// - Parameter linkPath: A decoded link path.
    /// - Returns: The named file in this file's root, or `nil` when `..` leaves the root.
    public func resolving(_ linkPath: String) -> FileKey? {
        var components: [Substring] = []
        if linkPath.hasPrefix("/") == false {
            components = Array(self.directoryComponents)
        }
        for segment in linkPath.split(separator: "/") where segment != "." {
            if segment == ".." {
                guard components.isEmpty == false else {
                    return nil
                }
                components.removeLast()
                continue
            }
            components.append(segment)
        }
        return FileKey(root: self.root, path: components.joined(separator: "/"))
    }

    /// The relative path a link in this file would use to name `target`, which must be in the
    /// same root: `..` segments up to the common directory, then the rest of `target`'s path.
    /// - Parameter target: A file in this file's root.
    /// - Returns: The path, without a leading `./`.
    public func relativePath(to target: FileKey) -> String {
        let from = Array(self.directoryComponents)
        let to = target.path.split(separator: "/")
        var common = 0
        while common < from.count, common < to.count - 1, from[common] == to[common] {
            common += 1
        }
        let parents = Array(repeating: "..", count: from.count - common)
        return (parents + to[common...].map(String.init)).joined(separator: "/")
    }
}
