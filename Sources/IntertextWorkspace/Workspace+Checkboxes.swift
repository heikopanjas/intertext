import IntertextCore
import IntertextIndex

/// Ticking checkboxes, the org way: parents and statistics cookies follow their children.
extension Workspace {
    /// The edit that toggles the checkbox of the innermost list item containing `offset`:
    /// unchecked or partial becomes checked, checked becomes unchecked.
    ///
    /// In org files the same edit updates every ancestor on the way up: a parent's checkbox
    /// becomes checked when all its child checkboxes are, partial when some are, and unchecked
    /// when none are, and every statistics cookie on the path, up to the heading the list is
    /// under, is recounted over its direct children. Markdown task lists have neither partial
    /// states nor cookies, so there only the item changes. The edit is one replacement from the
    /// first changed byte to the last, computed from the text the workspace indexed.
    /// - Parameters:
    ///   - file: The org or Markdown file.
    ///   - offset: A UTF-8 offset inside the item, such as where the user clicked.
    /// - Returns: The edit, for `file` at the text the workspace indexed.
    /// - Throws: ``WorkspaceError/unknownFile(_:)`` for a file the workspace doesn't have, and
    ///   ``WorkspaceError/noCheckbox(_:offset:)`` when no item with a checkbox contains `offset`.
    public func toggleCheckbox(in file: FileKey, at offset: Int) throws(WorkspaceError) -> FileEdit {
        guard let workspaceFile = self.files[file] else {
            throw WorkspaceError.unknownFile(file)
        }
        let blocks = workspaceFile.document.blocks
        guard let path = Self.itemPath(in: blocks, at: offset), let targetIndex = path.items.lastIndex(where: { $0.checkbox != nil }) else {
            throw WorkspaceError.noCheckbox(file, offset: offset)
        }
        let target = path.items[targetIndex]
        var update = CheckboxUpdate(isOrg: workspaceFile.tree.format == .org)
        update.set(target, to: target.checkbox == .checked ? .unchecked : .checked)
        if update.isOrg == true {
            for item in path.items[..<targetIndex].reversed() {
                update.follow(item, children: Self.children(of: item))
            }
            if let heading = path.heading {
                update.recount(heading.progress, over: Self.sectionItems(after: heading.index, in: blocks))
            }
        }
        return FileEdit(file: file, edit: update.edit(in: workspaceFile.tree.source))
    }

    /// The items from the outermost list down to the innermost item containing `offset`, and
    /// the heading the outermost list is under.
    private static func itemPath(in blocks: [Block], at offset: Int) -> (heading: (index: Int, progress: ProgressCookie?)?, items: [ListItem])? {
        var heading: (index: Int, progress: ProgressCookie?)?
        for (index, block) in blocks.enumerated() {
            if case .heading(let found) = block {
                heading = (index, found.progress)
            }
            if case .list(let list) = block, let items = Self.itemPath(in: list, at: offset) {
                return (heading, items)
            }
        }
        return nil
    }

    private static func itemPath(in list: ListBlock, at offset: Int) -> [ListItem]? {
        let contains = { (item: ListItem) -> Bool in
            return item.span.map { $0.start.utf8Offset <= offset && offset <= $0.end.utf8Offset } == true
        }
        guard let item = list.items.first(where: contains) else {
            return nil
        }
        let nested = Self.lists(in: item.blocks).lazy.compactMap { Self.itemPath(in: $0, at: offset) }.first
        return [item] + (nested ?? [])
    }

    private static func lists(in blocks: some Sequence<Block>) -> [ListBlock] {
        return blocks.compactMap { block in
            guard case .list(let list) = block else {
                return nil
            }
            return list
        }
    }

    /// The items of the lists directly inside `item`.
    private static func children(of item: ListItem) -> [ListItem] {
        return Self.lists(in: item.blocks).flatMap(\.items)
    }

    /// The items of the top-level lists in the heading's section, up to the next heading.
    private static func sectionItems(after heading: Int, in blocks: [Block]) -> [ListItem] {
        let section = blocks[(heading + 1)...].prefix { block in
            guard case .heading = block else {
                return true
            }
            return false
        }
        return Self.lists(in: section).flatMap(\.items)
    }
}
