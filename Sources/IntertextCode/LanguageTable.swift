/// The languages Intertext recognizes, and which files are plain text.
///
/// The table starts with the built-in languages; a caller adds or overrides entries by
/// appending to ``languages``. When several entries match, the last one wins.
public struct LanguageTable: Sendable, Equatable {
    public var languages: [CodeLanguage]
    /// File extensions without the dot, in lowercase, of plain text files.
    public var plainTextExtensions: Set<String>

    public init(languages: [CodeLanguage] = Self.builtInLanguages, plainTextExtensions: Set<String> = ["txt", "text"]) {
        self.languages = languages
        self.plainTextExtensions = plainTextExtensions
    }

    /// The language with identifier `id`.
    public func language(id: String) -> CodeLanguage? {
        return self.languages.last { $0.id == id }
    }

    /// The language of the file at `path`: by its whole file name first, then by its
    /// extension, compared without case.
    public func language(forPath path: String) -> CodeLanguage? {
        let name = Self.fileName(path)
        if let named = self.languages.last(where: { $0.fileNames.contains(name) }) {
            return named
        }
        guard let fileExtension = Self.fileExtension(name) else {
            return nil
        }
        return self.languages.last { $0.extensions.contains(fileExtension) }
    }

    /// Whether the file at `path` is plain text, by its extension.
    public func isPlainText(path: String) -> Bool {
        guard let fileExtension = Self.fileExtension(Self.fileName(path)) else {
            return false
        }
        return self.plainTextExtensions.contains(fileExtension)
    }

    private static func fileName(_ path: String) -> String {
        guard let slash = path.lastIndex(of: "/") else {
            return path
        }
        return String(path[path.index(after: slash)...])
    }

    /// The lowercased text after the last dot; `nil` without one, or for a name that only
    /// starts with a dot, such as `.profile`.
    private static func fileExtension(_ name: String) -> String? {
        guard let dot = name.lastIndex(of: "."), dot != name.startIndex else {
            return nil
        }
        return name[name.index(after: dot)...].lowercased()
    }
}
