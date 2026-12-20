import IntertextCore
import IntertextIndex
import IntertextReferences
import IntertextStyle

/// A document-centered editor model that keeps semantic content separate from presentation state.
public struct EditorModel: Sendable, Equatable {
    public var document: Document
    public var styleRules: [StyleRule]
    public var documentIndex: DocumentIndex
    public var transclusions: [Transclusion]

    public init(
        document: Document = Document(),
        styleRules: [StyleRule] = [],
        documentIndex: DocumentIndex = DocumentIndex(),
        transclusions: [Transclusion] = []
    ) {
        self.document = document
        self.styleRules = styleRules
        self.documentIndex = documentIndex
        self.transclusions = transclusions
    }
}
