/// A link's position: the file it is written in, and its index among that file's links.
struct LinkLocation: Sendable, Hashable, Comparable {
    var file: FileKey
    var index: Int

    static func < (lhs: LinkLocation, rhs: LinkLocation) -> Bool {
        if lhs.file != rhs.file {
            return lhs.file < rhs.file
        }
        return lhs.index < rhs.index
    }
}
