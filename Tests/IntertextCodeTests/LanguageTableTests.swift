import IntertextCode
import Testing

/// Recognizing languages and plain text by file name.
struct LanguageTableTests {

    @Test(arguments: [
        ("Sources/Main.swift", "swift"),
        ("lib/UTIL.PY", "python"),
        ("build/Makefile", "makefile"),
        ("Dockerfile", "dockerfile"),
        ("site/style.css", "css"),
        ("a.b.ts", "typescript")
    ])
    func languagesAreFoundByNameOrExtension(path: String, language: String) {
        #expect(LanguageTable().language(forPath: path)?.id == language)
    }

    @Test(arguments: ["notes.org", "README", ".profile", "dir.v2/README", "a.unknown"])
    func otherFilesHaveNoLanguage(path: String) {
        #expect(LanguageTable().language(forPath: path) == nil)
    }

    @Test
    func laterEntriesWin() {
        var table = LanguageTable()
        table.languages.append(CodeLanguage(id: "swift-custom", extensions: ["swift"], comment: CommentSyntax(prefix: "///")))
        table.languages.append(CodeLanguage(id: "swift", extensions: [], comment: nil))
        #expect(table.language(forPath: "a.swift")?.id == "swift-custom")
        #expect(table.language(id: "swift")?.comment == nil)
        #expect(table.language(id: "nothing") == nil)
    }

    @Test
    func plainTextIsFoundByExtension() {
        let table = LanguageTable(plainTextExtensions: ["txt", "log"])
        #expect(table.isPlainText(path: "a/NOTES.TXT") == true)
        #expect(table.isPlainText(path: "server.log") == true)
        #expect(table.isPlainText(path: "a.text") == false)
        #expect(table.isPlainText(path: ".txt") == false)
        #expect(LanguageTable().isPlainText(path: "a.text") == true)
    }

    @Test
    func markersFollowTheCommentSyntax() {
        #expect(CommentSyntax(prefix: "#").marker(id: "a1") == "# intertext-id: a1")
        #expect(CommentSyntax(prefix: "<!--", suffix: "-->").marker(id: "a1") == "<!-- intertext-id: a1 -->")
    }
}
