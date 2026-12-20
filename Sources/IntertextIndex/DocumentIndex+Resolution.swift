import Foundation
import IntertextCore

extension DocumentIndex {
    /// Resolves `address` as written in `source` against the current index.
    ///
    /// Paths resolve within `source`'s root, exactly as written; `id:` links across all roots;
    /// anchors against the first matching heading or block in document order.
    /// - Parameters:
    ///   - address: A link's parsed address.
    ///   - source: The file the link is written in.
    /// - Returns: The target, and the matched heading or block's span for `.section` and
    ///   `.anchor` targets.
    public func resolve(_ address: LinkAddress, from source: FileKey) -> (target: LinkTarget, span: SourceSpan?) {
        switch address {
            case .url(let raw):
                guard let url = URL(string: raw) else {
                    return (.unresolved(.invalidURL), nil)
                }
                return (.url(url), nil)
            case .id(let id):
                return self.resolveID(id)
            case .anchor(let anchor):
                return self.resolve(anchor, in: source)
            case .path(let path, let anchor):
                guard let file = source.resolving(path) else {
                    return (.unresolved(.outsideRoot), nil)
                }
                guard self.entries[file] != nil else {
                    return (.unresolved(.notFound), nil)
                }
                guard let anchor else {
                    return (.document(self.reference(to: file)), nil)
                }
                return self.resolve(anchor, in: file)
        }
    }

    private func resolveID(_ id: String) -> (target: LinkTarget, span: SourceSpan?) {
        let claims = self.idClaims[id] ?? []
        guard let claim = claims.first else {
            return (.unresolved(.notFound), nil)
        }
        guard claims.count == 1 else {
            return (.unresolved(.ambiguousID), nil)
        }
        switch claim {
            case .document(let file):
                return (.document(self.reference(to: file)), nil)
            case .heading(let file, _, let span):
                return (.section(self.reference(to: file), HeadingID(rawValue: id)), span)
            case .fragment(let file, _, let span):
                return (.fragment(self.reference(to: file), FragmentID(rawValue: id)), span)
        }
    }

    private func resolve(_ anchor: Anchor, in file: FileKey) -> (target: LinkTarget, span: SourceSpan?) {
        guard let entry = self.entries[file] else {
            return (.unresolved(.notFound), nil)
        }
        guard let position = entry.anchors[anchor] else {
            return (.unresolved(.anchorNotFound), nil)
        }
        return (.anchor(self.reference(to: file), anchor), entry.anchorSpans[position])
    }

    private func reference(to file: FileKey) -> DocumentRef {
        return DocumentRef(file: file, id: self.entries[file]?.summary.id)
    }
}
