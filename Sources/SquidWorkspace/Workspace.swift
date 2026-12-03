import Foundation
import SquidCore
import SquidIndex
import SquidMarkdown
import SquidNormalize
import SquidOrg

/// The org and Markdown files of one or more workspace roots: parsed, normalized, and indexed.
///
/// The workspace generates the format-specific edits the index can't: ID insertions and move
/// plans. It never writes files; the caller applies edits and reports the new content back
/// through ``update(file:source:)``.
public struct Workspace: Sendable {
    public private(set) var index = DocumentIndex()
    public private(set) var files: [FileKey: WorkspaceFile] = [:]
    private let makeID: @Sendable () -> String

    /// - Parameter makeID: Generates new document IDs; UUIDs by default.
    public init(makeID: @escaping @Sendable () -> String = { UUID().uuidString.lowercased() }) {
        self.makeID = makeID
    }

    /// Parses and indexes `source`, the file's exact text, as the current content of `file`,
    /// whose extension selects the format.
    ///
    /// A document without an ID carrier gets a provisional ID right away, which the index uses,
    /// and a pending insertion edit in ``idInsertions``. Updating the file again before the
    /// edit is applied keeps the same provisional ID. A present but unusable ID gets no edit.
    /// Throws ``WorkspaceError/unsupportedFormat(_:)`` for extensions other than `.org`, `.md`,
    /// and `.markdown`.
    public mutating func update(file: FileKey, source: String) throws -> Void {
        let tree = try Self.parse(source, as: file)
        let result = Self.normalize(tree)
        var document = result.document
        var insertion: SourceEdit?
        if document.id == nil {
            if Self.hasIDCarrier(tree) == false {
                let id = self.pendingID(of: file) ?? self.makeID()
                document.id = id
                insertion = Self.idInsertion(id, into: tree)
            }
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

    private static func parse(_ source: String, as file: FileKey) throws -> ParsedSyntaxTree {
        if Self.isOrg(file) == true {
            return .org(try OrgParser().parse(source))
        }
        let path = file.path.lowercased()
        guard path.hasSuffix(".md") == true || path.hasSuffix(".markdown") == true else {
            throw WorkspaceError.unsupportedFormat(file)
        }
        return .markdown(try MarkdownParser().parse(source))
    }

    private static func normalize(_ tree: ParsedSyntaxTree) -> NormalizationResult {
        switch tree {
            case .org(let orgTree):
                return Normalizer().normalize(org: orgTree)
            case .markdown(let markdownTree):
                return Normalizer().normalize(markdown: markdownTree)
        }
    }
}
