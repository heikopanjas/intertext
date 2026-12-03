import SquidCore
import SquidIndex

/// Move plans: the edits that keep links pointing at a moved file, and at its own targets.
extension Workspace {
    /// Plans moving `old` to `new` without changing its content.
    ///
    /// The plan covers path links in other files that resolve to `old`, then path links in the
    /// moved file whose spelling would name a different file from `new`. `id:` links follow the
    /// move by themselves. Within a root, a path is rewritten; across roots it becomes an `id:`
    /// link when the target has a usable ID and the link has no anchor.
    /// - Parameters:
    ///   - old: The file's current key.
    ///   - new: The key it moves to.
    /// - Returns: The plan; empty when `old` isn't in the workspace.
    public func planMove(from old: FileKey, to new: FileKey) -> MovePlan {
        guard let moved = self.files[old] else {
            return MovePlan(from: old, to: new)
        }
        var after = self.index
        after.remove(file: old)
        after.update(file: new, document: moved.document)

        var updates: [LinkUpdate] = []
        var insertions: [FileKey: SourceEdit] = [:]
        for link in self.index.backlinks(to: old) where link.source != old {
            guard case .path(_, let anchor) = link.address else {
                continue
            }
            let skipped = after.resolve(link.address, from: link.source).target
            if link.source.root == new.root {
                let path = link.source.relativePath(to: new)
                let edit = Self.pathRewrite(link, to: path, editing: link.source)
                updates.append(LinkUpdate(link: link, reason: .rewritePath, edits: [edit], targetIfSkipped: skipped))
            }
            else {
                updates.append(Self.idConversion(link, anchor: anchor, editing: link.source, target: moved, targetKey: new, skipped: skipped, insertions: &insertions))
            }
        }

        for link in self.index.links(from: old) {
            guard case .path(let path, let anchor) = link.address, let target = old.resolving(path) else {
                continue
            }
            let destination = target == old ? new : target
            guard new.resolving(path) != destination else {
                continue
            }
            let skipped = after.resolve(link.address, from: new).target
            if destination.root == new.root {
                let edit = Self.pathRewrite(link, to: new.relativePath(to: destination), editing: new)
                updates.append(LinkUpdate(link: link, reason: .rewritePath, edits: [edit], targetIfSkipped: skipped))
            }
            else {
                updates.append(
                    Self.idConversion(link, anchor: anchor, editing: new, target: self.files[destination], targetKey: destination, skipped: skipped, insertions: &insertions))
            }
        }

        let idInsertions = insertions.sorted { $0.key < $1.key }.map { FileEdit(file: $0.key, edit: $0.value) }
        return MovePlan(from: old, to: new, updates: updates, idInsertions: idInsertions)
    }

    private static func idConversion(
        _ link: DocumentLink,
        anchor: Anchor?,
        editing file: FileKey,
        target: WorkspaceFile?,
        targetKey: FileKey,
        skipped: LinkTarget,
        insertions: inout [FileKey: SourceEdit]
    ) -> LinkUpdate {
        guard anchor == nil else {
            return LinkUpdate(link: link, reason: .anchorCannotFollow, edits: [], targetIfSkipped: skipped)
        }
        guard let target, let id = target.document.id else {
            return LinkUpdate(link: link, reason: .noUsableID, edits: [], targetIfSkipped: skipped)
        }
        if let insertion = target.idInsertion {
            insertions[targetKey] = insertion
        }
        let edit = FileEdit(file: file, edit: SourceEdit(range: link.destinationSpan, replacement: "id:\(id)"))
        return LinkUpdate(link: link, reason: .convertToID, edits: [edit], targetIfSkipped: skipped)
    }

    /// Rewrites the path part of `link`'s destination to `path`, keeping the format's prefix
    /// and anchor as written: org's `file:` and `::search`, Markdown's `file:` and `#fragment`.
    private static func pathRewrite(_ link: DocumentLink, to path: String, editing file: FileKey) -> FileEdit {
        let raw = link.rawDestination
        var replacement: String
        if Self.isOrg(link.source) == true {
            let search = raw.firstRange(of: "::").map { String(raw[$0.lowerBound...]) } ?? ""
            if raw.hasPrefix("file:") == true {
                replacement = "file:" + path + search
            }
            else if path.hasPrefix("../") == true {
                replacement = path + search
            }
            else {
                // org reads an untyped link as a path only with a leading ./ or ../.
                replacement = "./" + path + search
            }
        }
        else {
            let fragment = raw.firstIndex(of: "#").map { String(raw[$0...]) } ?? ""
            replacement = Self.percentEncoded(path) + fragment
            if raw.hasPrefix("file:") == true {
                replacement = "file:" + replacement
            }
        }
        return FileEdit(file: file, edit: SourceEdit(range: link.destinationSpan, replacement: replacement))
    }

    private static let hexDigits = Array("0123456789ABCDEF")

    /// Encodes every byte outside the RFC 3986 unreserved set and `/`, so the path can't break
    /// Markdown link syntax.
    private static func percentEncoded(_ path: String) -> String {
        var result = ""
        for byte in path.utf8 {
            let character = Character(Unicode.Scalar(byte))
            if byte < 128, character.isLetter == true || character.isNumber == true || "-._~/".contains(character) == true {
                result.append(character)
            }
            else {
                result.append("%")
                result.append(Self.hexDigits[Int(byte >> 4)])
                result.append(Self.hexDigits[Int(byte & 0x0F)])
            }
        }
        return result
    }
}
