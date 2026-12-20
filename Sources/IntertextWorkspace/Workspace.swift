import Foundation
import IntertextCode
import IntertextCore
import IntertextIndex
import IntertextMarkdown
import IntertextNormalize
import IntertextOrg

/// The files of one or more workspace roots: parsed, normalized, and indexed.
///
/// org and Markdown files are parsed; plain text and source code files are kept verbatim.
/// The workspace generates the format-specific edits the index can't: ID insertions and move
/// plans. It never writes files; the caller applies edits and reports the new content back
/// through ``update(file:source:)``.
public struct Workspace: Sendable {
    public private(set) var index = DocumentIndex()
    public private(set) var files: [FileKey: WorkspaceFile] = [:]
    /// The languages and plain text extensions the workspace recognizes.
    public let languages: LanguageTable
    let makeID: @Sendable () -> String

    /// - Parameters:
    ///   - languages: The languages and plain text extensions to recognize; the built-in
    ///     ones by default.
    ///   - makeID: Generates new document IDs; UUIDs by default.
    public init(languages: LanguageTable = LanguageTable(), makeID: @escaping @Sendable () -> String = { UUID().uuidString.lowercased() }) {
        self.languages = languages
        self.makeID = makeID
    }

    /// Parses and indexes `source`, the file's exact text, as the current content of `file`,
    /// whose extension selects the format.
    ///
    /// An org or Markdown document without an ID carrier gets a provisional ID right away,
    /// which the index uses, and a pending insertion edit in ``idInsertions``. Updating the
    /// file again before the edit is applied keeps the same provisional ID. A present but
    /// unusable ID gets no edit. A plain text or source code file is indexed by its key, and
    /// by the ID in its `intertext-id:` marker when it has one; it gets a marker only on request,
    /// through ``createLink(to:in:at:label:kind:)`` or a move plan.
    ///
    /// Throws ``WorkspaceError/unsupportedFormat(_:)`` for a file that isn't org (`.org`),
    /// Markdown (`.md`, `.markdown`), plain text, or a language in ``languages``.
    public mutating func update(file: FileKey, source: String) throws -> Void {
        let tree = try self.parse(source, as: file)
        self.update(file: file, tree: tree)
    }

    /// Indexes `tree`, already parsed from the file's exact text, as the current content of
    /// `file`; see ``update(file:source:)``.
    public mutating func update(file: FileKey, tree: ParsedSyntaxTree) -> Void {
        let result = Self.normalize(tree)
        var document = result.document
        var insertion: SourceEdit?
        if document.id == nil, tree.isProse == true, Self.hasIDCarrier(tree) == false {
            let id = self.pendingID(of: file) ?? self.makeID()
            document.id = id
            insertion = Self.idInsertion(id, into: tree)
        }
        self.files[file] = WorkspaceFile(tree: tree, document: document, diagnostics: result.diagnostics, idInsertion: insertion)
        self.index.update(file: file, document: document)
    }

    /// Removes `file` from the workspace and the index.
    public mutating func remove(file: FileKey) -> Void {
        self.files[file] = nil
        self.index.remove(file: file)
    }

    /// The normalization and index diagnostics for `file`.
    public func diagnostics(for file: FileKey) -> [Diagnostic] {
        return (self.files[file]?.diagnostics ?? []) + self.index.diagnostics(for: file)
    }

    /// The pending ID insertion edits, one per file without an ID carrier, sorted by file.
    public var idInsertions: [FileEdit] {
        var edits: [FileEdit] = []
        for (file, workspaceFile) in self.files.sorted(by: { $0.key < $1.key }) {
            if let insertion = workspaceFile.idInsertion {
                edits.append(FileEdit(file: file, edit: insertion))
            }
        }
        return edits
    }

    /// Whether `file`'s extension makes it an org file; otherwise it is Markdown.
    static func isOrg(_ file: FileKey) -> Bool {
        return file.path.lowercased().hasSuffix(".org")
    }

    private func pendingID(of file: FileKey) -> String? {
        guard let existing = self.files[file] else {
            return nil
        }
        guard existing.idInsertion != nil else {
            return nil
        }
        return existing.document.id
    }

    /// Parses `source` in the format `file`'s name selects: org, Markdown, a language in
    /// ``languages``, or plain text. Throws ``WorkspaceError/unsupportedFormat(_:)`` for any
    /// other file.
    public func parse(_ source: String, as file: FileKey) throws(WorkspaceError) -> ParsedSyntaxTree {
        if Self.isOrg(file) == true {
            return .org(OrgParser().syntaxTree(source))
        }
        let path = file.path.lowercased()
        if path.hasSuffix(".md") == true || path.hasSuffix(".markdown") == true {
            return .markdown(MarkdownParser().syntaxTree(source))
        }
        if let language = self.languages.language(forPath: file.path) {
            return .code(source, language: language)
        }
        guard self.languages.isPlainText(path: file.path) == true else {
            throw WorkspaceError.unsupportedFormat(file)
        }
        return .text(source)
    }

    static func normalize(_ tree: ParsedSyntaxTree) -> NormalizationResult {
        switch tree {
            case .org(let orgTree):
                return Normalizer().normalize(org: orgTree)
            case .markdown(let markdownTree):
                return Normalizer().normalize(markdown: markdownTree)
            case .text(let source):
                return Normalizer().normalize(text: source)
            case .code(let source, let language):
                return Normalizer().normalize(code: source, language: language)
        }
    }
}
