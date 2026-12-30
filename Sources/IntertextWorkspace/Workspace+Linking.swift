import IntertextCore
import IntertextIndex

/// Creating links and transclusions by ID, inserting the target's ID when it has none.
extension Workspace {
    /// The edits that insert a link or transclusion to `destination` into `file` at `location`.
    ///
    /// A target without an ID gets one: an org or Markdown document its pending provisional
    /// ID, a source code file a new `intertext-id:` marker, a heading or block a new ID inserted
    /// into its file. A transclusion is inserted as its own line, so `location` should be a
    /// line start.
    /// - Parameters:
    ///   - destination: The document, heading, or block to point at.
    ///   - file: The org or Markdown file to insert into; its format decides the syntax.
    ///   - location: Where to insert.
    ///   - label: The link label; empty for none.
    ///   - kind: A link or a transclusion.
    /// - Returns: The edits, or `nil` when `file` or the target isn't in the workspace, `file`
    ///   is plain text or code, the format can't write `label`, such as `]]` in org, several
    ///   elements claim the target's ID, or the target can't carry one: an org list item, a
    ///   document or element whose ID is unusable, plain text, or code without a safe place for
    ///   a comment.
    public func createLink(to destination: LinkDestination, in file: FileKey, at location: SourceLocation, label: String, kind: LinkKind) -> LinkCreation? {
        guard let source = self.files[file], source.tree.isProse == true else {
            return nil
        }
        var generated: [TargetElement: (id: String, insertion: FileEdit?)] = [:]
        guard let target = self.targetID(for: destination, generated: &generated) else {
            return nil
        }
        guard let text = LinkSyntax(isOrg: Self.isOrg(file)).text(id: target.id, label: label, kind: kind, newline: Self.newline(of: source.tree.source)) else {
            return nil
        }
        let insertion = FileEdit(file: file, edit: SourceEdit(range: SourceSpan(start: location, end: location), replacement: text))
        return LinkCreation(id: target.id, text: text, edits: [target.insertion, insertion].compactMap { $0 })
    }

    /// The ID `destination` has or gets, and the edit that inserts it when it is new or still
    /// pending. `generated` remembers IDs assigned during one plan, so every link to the same
    /// element gets the same ID.
    func targetID(for destination: LinkDestination, generated: inout [TargetElement: (id: String, insertion: FileEdit?)]) -> (id: String, insertion: FileEdit?)? {
        switch destination {
            case .document(let file):
                guard let target = self.files[file] else {
                    return nil
                }
                if let id = target.document.id {
                    return self.isAmbiguous(id) == true ? nil : (id, target.idInsertion.map { FileEdit(file: file, edit: $0) })
                }
                return self.requestedID(of: file, target: target, generated: &generated)
            case .element(let file, let span):
                return self.elementID(TargetElement(file: file, span: span, isListItem: false), generated: &generated)
            case .listItem(let file, let span):
                return self.elementID(TargetElement(file: file, span: span, isListItem: true), generated: &generated)
        }
    }

    /// A new ID for a document that gets one only on request: a source code file without a
    /// marker. An org or Markdown document without an ID has an unusable carrier, since
    /// every other one has a provisional ID, so it gets none.
    private func requestedID(
        of file: FileKey,
        target: WorkspaceFile,
        generated: inout [TargetElement: (id: String, insertion: FileEdit?)]
    ) -> (id: String, insertion: FileEdit?)? {
        guard target.tree.isProse == false, Self.hasIDCarrier(target.tree) == false else {
            return nil
        }
        let element = TargetElement(file: file, span: nil, isListItem: false)
        if let known = generated[element] {
            return known
        }
        let id = self.makeID()
        guard self.isFree(id) == true, let edit = Self.idInsertion(id, into: target.tree) else {
            return nil
        }
        generated[element] = (id, FileEdit(file: file, edit: edit))
        return (id, FileEdit(file: file, edit: edit))
    }

    private func elementID(_ element: TargetElement, generated: inout [TargetElement: (id: String, insertion: FileEdit?)]) -> (id: String, insertion: FileEdit?)? {
        guard let target = self.files[element.file] else {
            return nil
        }
        if let id = Self.existingID(of: element, in: target.document.blocks) {
            return self.isAmbiguous(id) == true ? nil : (id, nil)
        }
        if let known = generated[element] {
            return known
        }
        let id = self.makeID()
        guard self.isFree(id) == true, let edit = Self.idInsertion(id, for: element, in: target.tree), Self.identifies(id, element, after: edit, in: target.tree) == true else {
            return nil
        }
        generated[element] = (id, FileEdit(file: element.file, edit: edit))
        return (id, FileEdit(file: element.file, edit: edit))
    }

    /// Whether several documents or elements claim the ID, so a link to it leads nowhere.
    private func isAmbiguous(_ id: String) -> Bool {
        return self.index.resolve(.id(id), from: FileKey(root: "", path: "")).target == .unresolved(.ambiguousID)
    }

    private func isFree(_ id: String) -> Bool {
        return self.index.resolve(.id(id), from: FileKey(root: "", path: "")).target == .unresolved(.notFound)
    }

    /// Whether the element, and nothing else in its file, has the ID after `edit`. It doesn't
    /// when its carrier already holds an ID that can't be used, such as an empty one.
    private static func identifies(_ id: String, _ element: TargetElement, after edit: SourceEdit, in tree: ParsedSyntaxTree) -> Bool {
        let start = element.span.map { span in
            // The edit moves an element it is above of.
            return span.start.utf8Offset + (edit.range.start.utf8Offset <= span.start.utf8Offset ? edit.replacement.utf8.count : 0)
        }
        let found = edit.applied(to: tree.source).map { Self.starts(of: id, in: Self.normalize(tree.reparsed($0)).document.blocks) }
        return found == [start].compactMap { $0 }
    }

    /// Where the elements with the ID start, searching nested lists too.
    private static func starts(of id: String, in blocks: [Block]) -> [Int] {
        return blocks.flatMap { block -> [Int] in
            var elements: [(id: String?, span: SourceSpan?)] = []
            switch block {
                case .heading(let heading):
                    elements = [(heading.id, heading.span)]
                case .paragraph(let paragraph):
                    elements = [(paragraph.id, paragraph.span)]
                case .codeBlock(let codeBlock):
                    elements = [(codeBlock.id, codeBlock.span)]
                case .list(let list):
                    elements = [(list.id, list.span)] + list.items.map { ($0.id, $0.span) }
                    return elements.filter { $0.id == id }.compactMap(\.span?.start.utf8Offset) + list.items.flatMap { Self.starts(of: id, in: $0.blocks) }
                default:
                    break
            }
            return elements.filter { $0.id == id }.compactMap(\.span?.start.utf8Offset)
        }
    }

    /// The ID of the element, searching nested lists too.
    private static func existingID(of element: TargetElement, in blocks: [Block]) -> String? {
        for block in blocks {
            switch block {
                case .heading(let heading) where heading.span == element.span && element.isListItem == false:
                    return heading.id
                case .paragraph(let paragraph) where paragraph.span == element.span && element.isListItem == false:
                    return paragraph.id
                case .codeBlock(let codeBlock) where codeBlock.span == element.span && element.isListItem == false:
                    return codeBlock.id
                case .list(let list):
                    if list.span == element.span, element.isListItem == false {
                        return list.id
                    }
                    for item in list.items {
                        if item.span == element.span, element.isListItem == true {
                            return item.id
                        }
                        if let nested = Self.existingID(of: element, in: item.blocks) {
                            return nested
                        }
                    }
                default:
                    continue
            }
        }
        return nil
    }
}
