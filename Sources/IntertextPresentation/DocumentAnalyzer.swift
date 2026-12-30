import IntertextCode
import IntertextCore
import IntertextMarkdown
import IntertextNormalize
import IntertextOrg
import IntertextStyle
import IntertextText

/// The analysis adapter: turns one revision of a source document into a presentation
/// snapshot by parsing, normalizing, and resolving styles.
///
/// Analysis is a pure function of an immutable `SourceDocument` value, so a host can run it
/// on any thread or task while editing continues, and hand the result to a
/// ``PresentationTracker``, which keeps late results from replacing newer ones.
public struct DocumentAnalyzer: Sendable {
    public let theme: Theme
    /// The languages whose comment syntax finds a code document's `intertext-id:` marker.
    public let languages: LanguageTable
    /// Tells presentations of the same text apart: the one of a higher generation is newer.
    ///
    /// Advance it when the same text has to look different from now on, because the theme
    /// changed or because a transclusion shows something else. A tracker then takes the new
    /// presentation in place of the shown one, although the revision is the same, and
    /// `update(_:to:through:)` doesn't reuse blocks of an earlier generation. What the
    /// transclusions show can't be compared, so nothing else tells an analyzer that it changed.
    public var generation: Int
    private let transclusions: @Sendable (TransclusionBlock) -> [Block]

    /// - Parameters:
    ///   - theme: The rules that style the presentation.
    ///   - languages: The languages to recognize; the built-in ones by default.
    ///   - generation: Higher than that of every analyzer used for the documents before; 0 when
    ///     neither the theme nor the transclusions ever change.
    ///   - transclusions: The blocks to show for a transclusion, such as a workspace's
    ///     expansion of it; empty when the target is unavailable. Transclusions inside
    ///     those blocks show as their link line and aren't expanded again.
    public init(
        theme: Theme = Theme(),
        languages: LanguageTable = LanguageTable(),
        generation: Int = 0,
        transclusions: @escaping @Sendable (TransclusionBlock) -> [Block] = { _ in return [] }
    ) {
        self.theme = theme
        self.generation = generation
        self.languages = languages
        self.transclusions = transclusions
    }

    /// The presentation of `document`'s current text. org and Markdown are parsed; plain
    /// text becomes one verbatim block and source code one code block, both exactly as
    /// written. An unknown format is shown verbatim as one raw block.
    public func analyze(_ document: SourceDocument) -> PresentationSnapshot {
        let source = document.text.string
        let segments: [NormalizedSegment]
        switch document.identity.format {
            case .org:
                segments = Normalizer().segments(org: source)
            case .markdown:
                segments = Normalizer().segments(markdown: source)
            case .text:
                segments = [Self.whole(source, Normalizer().normalize(text: source))]
            case .code:
                let language = document.identity.language.map { self.languages.language(id: $0) ?? CodeLanguage(id: $0) }
                segments = [Self.whole(source, Normalizer().normalize(code: source, language: language))]
            case .unknown:
                segments = [Self.whole(source, Self.verbatim(source, format: document.identity.format))]
        }
        return PresentationSnapshot(
            document: document.identity.uri, revision: document.revision, generation: self.generation, segments: segments.map(self.presentationSegment),
            startLine: 1, basis: self.basis(of: document), derivation: nil)
    }

    /// What a snapshot of `document` by this analyzer is based on.
    func basis(of document: SourceDocument) -> SnapshotBasis {
        return SnapshotBasis(text: document.text, format: document.identity.format, theme: self.theme)
    }

    /// Styles and flattens a normalized segment with this analyzer's theme and transclusions.
    func presentationSegment(_ segment: NormalizedSegment) -> PresentationSegment {
        return PresentationSegment(segment, theme: self.theme, transclusions: self.transclusions)
    }

    /// `result` as one segment covering all of `source`. It counts as a header segment, so
    /// every edit analyzes the document again in full.
    private static func whole(_ source: String, _ result: NormalizationResult) -> NormalizedSegment {
        var scanner = SourceScanner(source)
        scanner.advanceToEnd()
        return NormalizedSegment(
            start: .start, end: scanner.location, dependencyEnd: nil, carriesState: false, hasContent: true, isHeader: true, result: result)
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
