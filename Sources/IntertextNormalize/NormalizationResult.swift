import IntertextCore

/// The output of normalizing a syntax tree: the semantic document plus any
/// diagnostics produced along the way.
///
/// Tree diagnostics come first, then normalization diagnostics, each in
/// source order — callers relying on diagnostic order should not need to sort.
public struct NormalizationResult: Sendable, Equatable {
    public var document: Document
    public var diagnostics: [Diagnostic]
    /// Where each block's content came from in the source, one entry per `document.blocks`
    /// element, in the same order. Text runs and inline code have no spans in the document
    /// model; their origins live here.
    public var origins: [BlockOrigin]

    public init(document: Document, diagnostics: [Diagnostic] = [], origins: [BlockOrigin] = []) {
        self.document = document
        self.diagnostics = diagnostics
        self.origins = origins
    }
}
