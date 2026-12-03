import SquidCore
import SquidIndex
import SquidReferences
import SquidStyle
import Testing

@testable import SquidEditor

struct EditorModelTests {

    @Test
    func defaultsToEmptyDocumentAndEmptyCollections() {
        let model = EditorModel()
        #expect(model.document == Document())
        #expect(model.styleRules.isEmpty == true)
        #expect(model.documentIndex == DocumentIndex())
        #expect(model.quotedReferences.isEmpty == true)
    }

    @Test
    func explicitValuesAreRetained() {
        let document = Document(blocks: [.paragraph(Paragraph(inlines: [.text("hi")]))])
        let styleRules = [StyleRule(selector: .document)]
        var index = DocumentIndex()
        index.update(file: FileKey(root: "notes", path: "a.md"), document: Document(id: "x"))
        let quotes = [QuotedReference(target: .unresolved(.notFound), displayMode: .inline)]

        let model = EditorModel(document: document, styleRules: styleRules, documentIndex: index, quotedReferences: quotes)
        #expect(model.document == document)
        #expect(model.styleRules == styleRules)
        #expect(model.documentIndex == index)
        #expect(model.quotedReferences == quotes)
    }

    @Test
    func equatable() {
        #expect(EditorModel() == EditorModel())
        #expect(EditorModel(styleRules: [StyleRule(selector: .document)]) != EditorModel())
    }
}
