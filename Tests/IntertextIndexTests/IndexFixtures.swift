import IntertextCore
import IntertextMarkdown
import IntertextNormalize
import IntertextOrg

@testable import IntertextIndex

/// Builds documents from real org and Markdown text, so index tests read like the files they
/// index.
enum IndexFixtures {
    static func key(_ path: String, root: String = "notes") -> FileKey {
        return FileKey(root: root, path: path)
    }

    /// Parses and normalizes `source` as org when `file` ends in `.org`, otherwise Markdown.
    /// The parsers never throw, so `try?` only satisfies the `Parser` signature.
    static func document(_ file: FileKey, _ source: String) -> Document {
        if file.path.hasSuffix(".org") == true {
            let tree = (try? OrgParser().parse(source)) ?? OrgSyntaxTree(source: source)
            return Normalizer().normalize(org: tree).document
        }
        let tree = (try? MarkdownParser().parse(source)) ?? MarkdownSyntaxTree(source: source)
        return Normalizer().normalize(markdown: tree).document
    }

    static func index(_ files: [(FileKey, String)]) -> DocumentIndex {
        var index = DocumentIndex()
        for (file, source) in files {
            index.update(file: file, document: Self.document(file, source))
        }
        return index
    }
}
