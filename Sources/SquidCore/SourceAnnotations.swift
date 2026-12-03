import Foundation

/// What one analysis found in one revision of a source document: symbols, token
/// classifications, and diagnostics, all over UTF-8 ranges of that revision's text.
///
/// Each kind is `nil` when the analysis didn't produce it, for example because a language
/// server lacks the capability; an empty list means it ran and found nothing.
public struct SourceAnnotations: Sendable, Equatable {
    public var document: URL
    /// The revision whose text the ranges refer to.
    public var revision: SourceRevision
    public var symbols: SymbolOutline?
    public var tokens: [TokenClassification]?
    public var diagnostics: [AnalysisDiagnostic]?

    public init(
        document: URL,
        revision: SourceRevision,
        symbols: SymbolOutline? = nil,
        tokens: [TokenClassification]? = nil,
        diagnostics: [AnalysisDiagnostic]? = nil
    ) {
        self.document = document
        self.revision = revision
        self.symbols = symbols
        self.tokens = tokens
        self.diagnostics = diagnostics
    }
}
