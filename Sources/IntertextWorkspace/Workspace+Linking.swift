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
    ///   is plain text or code, or the target can't carry an ID: an org list item, a document
    ///   whose ID is unusable, plain text, or code in a language without comments.
    public func createLink(to destination: LinkDestination, in file: FileKey, at location: SourceLocation, label: String, kind: LinkKind) -> LinkCreation? {
        guard let source = self.files[file], source.tree.isProse == true else {
            return nil
        }
        var generated: [TargetElement: (id: String, insertion: FileEdit?)] = [:]
        guard let target = self.targetID(for: destination, generated: &generated) else {
            return nil
        }
        let text = Self.linkText(id: target.id, label: label, kind: kind, isOrg: Self.isOrg(file), newline: Self.newline(of: source.tree.source))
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
                    return (id, target.idInsertion.map { FileEdit(file: file, edit: $0) })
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
        guard let edit = Self.idInsertion(id, into: target.tree) else {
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
            return (id, nil)
        }
        if let known = generated[element] {
            return known
        }
        let id = self.makeID()
        guard let edit = Self.idInsertion(id, for: element, in: target.tree) else {
            return nil
        }
        generated[element] = (id, FileEdit(file: element.file, edit: edit))
        return (id, FileEdit(file: element.file, edit: edit))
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

    private static func linkText(id: String, label: String, kind: LinkKind, isOrg: Bool, newline: String) -> String {
        if isOrg == true {
            let link = label.isEmpty == true ? "[[id:\(id)]]" : "[[id:\(id)][\(label)]]"
            return kind == .transclusion ? "#+TRANSCLUDE: \(link)\(newline)" : link
        }
        let link = "[\(label)](id:\(id))"
        return kind == .transclusion ? "\(link) <!-- transclude -->\(newline)" : link
    }
}
