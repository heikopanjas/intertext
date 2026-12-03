import SquidCore
import SquidMarkdown
import SquidNormalize
import SquidOrg
import SquidStyle
import SquidText

/// The analysis adapter: turns one revision of a source document into a presentation
/// snapshot by parsing, normalizing, and resolving styles.
///
/// Analysis is a pure function of an immutable `SourceDocument` value, so a host can run it
/// on any thread or task while editing continues, and hand the result to a
/// ``PresentationTracker``, which keeps late results from replacing newer ones. Every
/// revision is analyzed in full; incremental analysis comes only where measurements demand
/// it.
public struct DocumentAnalyzer: Sendable {
    public let theme: Theme
    private let transclusions: @Sendable (TransclusionBlock) -> [Block]

    /// - Parameters:
    ///   - theme: The rules that style the presentation.
    ///   - transclusions: The blocks to show for a transclusion, such as a workspace's
    ///     expansion of it; empty when the target is unavailable.
    public init(theme: Theme = Theme(), transclusions: @escaping @Sendable (TransclusionBlock) -> [Block] = { _ in return [] }) {
        self.theme = theme
        self.transclusions = transclusions
    }

    /// The presentation of `document`'s current text. org and Markdown are parsed; any
    /// other format is shown verbatim as one raw block.
    public func analyze(_ document: SourceDocument) -> PresentationSnapshot {
        let source = document.text.string
        let result: NormalizationResult
        switch document.identity.format {
            case .org:
                result = Normalizer().normalize(org: OrgParser().syntaxTree(source))
            case .markdown:
                result = Normalizer().normalize(markdown: MarkdownParser().syntaxTree(source))
            case .unknown:
                result = Self.verbatim(source, format: document.identity.format)
        }
        return PresentationSnapshot(
            document: document.identity.uri, revision: document.revision, content: result.document, origins: result.origins, diagnostics: result.diagnostics,
            theme: self.theme, transclusions: self.transclusions)
    }

    /// `source` as one raw block, mapped byte for byte.
    private static func verbatim(_ source: String, format: SourceFormat) -> NormalizationResult {
        var scanner = SourceScanner(source)
        scanner.advanceToEnd()
        let span = SourceSpan(start: .start, end: scanner.location)
        let length = source.utf8.count
        let origin = BlockOrigin(span: span, text: [TextOrigin(text: 0 ..< length, source: 0 ..< length)])
        return NormalizationResult(document: Document(blocks: [.raw(RawBlock(format: format, text: source, span: span))]), origins: [origin])
    }
}
