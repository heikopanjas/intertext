import IntertextCore
import IntertextNormalize
import IntertextStyle

/// One analyzed segment of a document: its blocks, content, and diagnostics, with positions
/// relative to where the segment started when it was analyzed.
///
/// An edit before the segment moves it without changing it; the snapshot then shifts its
/// positions only when they are read.
struct PresentationSegment: Sendable {
    /// The segment's length in UTF-8 bytes, trailing blank lines included.
    let length: Int
    /// The line terminators in it.
    let lineBreaks: Int
    /// How many bytes past its end its parse read; `nil` when it read to the end of the text.
    let lookahead: Int?
    let hasContent: Bool
    let isHeader: Bool
    /// The segment's start when it was analyzed; its stored positions belong there.
    let base: SourceLocation
    let content: [Block]
    let diagnostics: [Diagnostic]
    let blocks: [PresentationBlock]
    /// The ID and metadata a header segment sets.
    let header: Document

    /// Styles and flattens a normalized segment.
    init(_ segment: NormalizedSegment, theme: Theme, transclusions: @escaping (TransclusionBlock) -> [Block]) {
        let content = Document(blocks: segment.result.document.blocks)
        var builder = PresentationBuilder(theme: theme, transclusions: transclusions)
        builder.add(content.blocks, styles: theme.resolve(content).blocks, origins: segment.result.origins, containers: [], isGenerated: false)
        self.length = segment.end.utf8Offset - segment.start.utf8Offset
        self.lineBreaks = segment.end.line - segment.start.line
        self.lookahead = segment.dependencyEnd.map { max(0, $0.utf8Offset - segment.end.utf8Offset) }
        self.hasContent = segment.hasContent
        self.isHeader = segment.isHeader
        self.base = segment.start
        self.content = content.blocks
        self.diagnostics = segment.result.diagnostics
        self.blocks = builder.blocks
        self.header = Document(id: segment.result.document.id, metadata: segment.result.document.metadata)
    }
}
