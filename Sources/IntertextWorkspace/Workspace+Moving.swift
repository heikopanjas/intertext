import IntertextCore
import IntertextIndex
import IntertextOrg

/// Move plans: the edits that keep links pointing at a moved file, and at its own targets.
extension Workspace {
    /// Plans moving `old` to `new` without changing its content.
    ///
    /// The plan covers path links in other files that resolve to `old`, then path links in the
    /// moved file whose spelling would name a different file from `new`. `id:` links follow the
    /// move by themselves. Within a root, a path is rewritten; across roots, and where the
    /// format can't write the new path, such as one with `::` in org, it becomes an `id:` link to
    /// the document, or, when the link has an anchor, to the heading or block the anchor
    /// matches, assigning it an ID if it has none.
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
        var insertions: [FileEdit] = []
        var generated: [TargetElement: (id: String, insertion: FileEdit?)] = [:]
        for link in self.index.backlinks(to: old) where link.source != old {
            guard case .path(_, let anchor) = link.address else {
                continue
            }
            let skipped = after.resolve(link.address, from: link.source).target
            if link.source.root == new.root, let edit = Self.pathRewrite(link, to: link.source.relativePath(to: new), anchor: anchor, editing: link.source) {
                updates.append(LinkUpdate(link: link, reason: .rewritePath, edits: [edit], targetIfSkipped: skipped))
            }
            else {
                let update = self.idConversion(
                    link, anchor: anchor, editing: link.source, target: old, targetKey: new, skipped: skipped, generated: &generated, insertions: &insertions)
                updates.append(update)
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
            if destination.root == new.root, let edit = Self.pathRewrite(link, to: new.relativePath(to: destination), anchor: anchor, editing: new) {
                updates.append(LinkUpdate(link: link, reason: .rewritePath, edits: [edit], targetIfSkipped: skipped))
            }
            else {
                let update = self.idConversion(
                    link, anchor: anchor, editing: new, target: destination, targetKey: destination, skipped: skipped, generated: &generated, insertions: &insertions)
                updates.append(update)
            }
        }

        let idInsertions = insertions.sorted { ($0.file, $0.edit.range.start.utf8Offset) < ($1.file, $1.edit.range.start.utf8Offset) }
        return MovePlan(from: old, to: new, updates: updates, idInsertions: idInsertions)
    }

    /// Converts `link` to an `id:` link: to the document `target`, or, with an anchor, to the
    /// heading or block the anchor matched. Insertions are expressed against `targetKey`, the
    /// target's key after the move.
    private func idConversion(
        _ link: DocumentLink,
        anchor: Anchor?,
        editing file: FileKey,
        target: FileKey,
        targetKey: FileKey,
        skipped: LinkTarget,
        generated: inout [TargetElement: (id: String, insertion: FileEdit?)],
        insertions: inout [FileEdit]
    ) -> LinkUpdate {
        var destination = LinkDestination.document(target)
        if anchor != nil {
            guard let span = link.targetSpan else {
                return LinkUpdate(link: link, reason: .anchorCannotFollow, edits: [], targetIfSkipped: skipped)
            }
            destination = .element(target, span: span)
        }
        guard let identity = self.targetID(for: destination, generated: &generated) else {
            return LinkUpdate(link: link, reason: .noUsableID, edits: [], targetIfSkipped: skipped)
        }
        if let insertion = identity.insertion {
            let rekeyed = FileEdit(file: targetKey, edit: insertion.edit)
            if insertions.contains(rekeyed) == false {
                insertions.append(rekeyed)
            }
        }
        let edit = FileEdit(file: file, edit: SourceEdit(range: link.destinationSpan, replacement: LinkSyntax(isOrg: Self.isOrg(link.source)).destination(id: identity.id)))
        return LinkUpdate(link: link, reason: .convertToID, edits: [edit], targetIfSkipped: skipped)
    }

    /// Rewrites the path part of `link`'s destination to `path`, keeping the format's prefix
    /// and anchor as written: org's `file:` and `::search`, Markdown's `file:` and `#fragment`.
    /// `nil` when the link wouldn't name `path` then.
    private static func pathRewrite(_ link: DocumentLink, to path: String, anchor: Anchor?, editing file: FileKey) -> FileEdit? {
        let raw = link.rawDestination
        var replacement: String
        if Self.isOrg(link.source) == true {
            let search = raw.firstRange(of: "::").map { String(raw[$0.lowerBound...]) } ?? ""
            let written = OrgLinkEscape.escaped(path) + search
            if raw.hasPrefix("file:") == true {
                replacement = "file:" + written
            }
            else if path.hasPrefix("../") == true {
                replacement = written
            }
            else {
                // org reads an untyped link as a path only with a leading ./ or ../.
                replacement = "./" + written
            }
        }
        else {
            let fragment = raw.firstIndex(of: "#").map { String(raw[$0...]) } ?? ""
            replacement = Self.percentEncoded(path) + fragment
            if raw.hasPrefix("file:") == true {
                replacement = "file:" + replacement
            }
        }
        let isDotted = replacement.hasPrefix("./") == true && path.hasPrefix("./") == false
        guard LinkSyntax(isOrg: Self.isOrg(link.source)).reads(replacement, as: isDotted == true ? "./" + path : path, anchor: anchor) == true else {
            return nil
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
