import IntertextCode
import IntertextCore

/// Projections of general text and source code, which Intertext keeps verbatim.
extension Normalizer {
    /// Projects plain text into one ``VerbatimBlock`` holding `source` exactly: Intertext infers
    /// no structure from it, and org or Markdown markup in it stays text. Its origin maps
    /// every byte to itself.
    public func normalize(text source: String) -> NormalizationResult {
        let span = Self.wholeSpan(of: source)
        let origin = BlockOrigin(span: span, text: Self.verbatimOrigins(source, at: 0))
        return NormalizationResult(document: Document(blocks: [.verbatim(VerbatimBlock(text: source, span: span))]), origins: [origin])
    }

    /// Projects a source code file into one ``CodeBlock`` holding `source` exactly, line
    /// terminators included, unlike code blocks inside org and Markdown documents. A usable
    /// `intertext-id:` marker in the file's header becomes the document's ID; an unusable one
    /// gets an error diagnostic.
    /// - Parameters:
    ///   - source: The file's exact text.
    ///   - language: The file's language; `nil` when unknown. A language without a comment
    ///     syntax has no marker.
    /// - Returns: The document with its one code block and ID, the block's origin, and any
    ///   marker diagnostic.
    public func normalize(code source: String, language: CodeLanguage?) -> NormalizationResult {
        let span = Self.wholeSpan(of: source)
        var identity: (id: String?, diagnostics: [Diagnostic]) = (nil, [])
        if let comment = language?.comment, let marker = CodeHeader(source: source, comment: comment).marker {
            identity = self.validatedID([(marker.value, marker.valueSpan)], carrier: "intertext-id marker")
        }
        let block = CodeBlock(language: language?.id, text: source, span: span)
        let origin = BlockOrigin(span: span, text: Self.verbatimOrigins(source, at: 0))
        return NormalizationResult(document: Document(id: identity.id, blocks: [.codeBlock(block)]), diagnostics: identity.diagnostics, origins: [origin])
    }

    /// The span from the start of `source` to its end.
    private static func wholeSpan(of source: String) -> SourceSpan {
        var scanner = SourceScanner(source)
        scanner.advanceToEnd()
        return SourceSpan(start: .start, end: scanner.location)
    }
}
