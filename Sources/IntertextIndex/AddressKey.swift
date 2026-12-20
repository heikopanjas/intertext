import IntertextCore

/// The name a link depends on: the file a path resolves to, or a raw ID. When what a name
/// refers to changes, the index re-resolves exactly the links registered under it.
enum AddressKey: Sendable, Hashable {
    case file(FileKey)
    case id(String)

    /// The key for `address` written in `source`; `nil` when the link depends on nothing
    /// outside `source` (anchors, URLs, and paths that leave the root).
    init?(_ address: LinkAddress, from source: FileKey) {
        switch address {
            case .path(let path, _):
                guard let file = source.resolving(path) else {
                    return nil
                }
                self = .file(file)
            case .id(let id):
                self = .id(id)
            case .anchor:
                return nil
            case .url:
                return nil
        }
    }
}
