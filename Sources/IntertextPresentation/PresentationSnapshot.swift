import Foundation
import IntertextCore
import IntertextNormalize
import IntertextStyle

/// What a frontend renders for one revision of a document: flat blocks of styled runs, each
/// run mapped back to the source.
///
/// A snapshot is an immutable value tied to the revision it was built from. Intertext stops
/// here: wrapping, layout, hit testing, and drawing belong to the frontend, which maps the
/// positions it works with back to source offsets through ``sourceOffset(at:affinity:)``.
///
/// The blocks are stored in segments of the document, so that an incremental update
/// (`DocumentAnalyzer.update(_:to:through:)`) replaces only the segments an edit touched and
/// moves the others without copying them. Read single blocks through ``blockCount`` and
/// ``block(at:)``; ``blocks``, ``content``, and ``diagnostics`` build their whole value on
/// each read.
public struct PresentationSnapshot: Sendable, Equatable {
    /// The URI of the presented document.
    public let document: URL
    /// The source revision the snapshot was built from.
    public let revision: SourceRevision
    /// Which of several presentations of the same revision is newer; see
    /// ``DocumentAnalyzer/generation``.
    public let generation: Int
    let segments: [PresentationSegment]
    /// One start per segment, then the totals.
    let starts: [SegmentStart]
    /// The document's ID and metadata.
    let header: Document
    /// `nil` when the snapshot was built from content, whose text isn't known, so it can't be
    /// updated incrementally.
    let basis: SnapshotBasis?
    let derivation: SnapshotDerivation?

    /// Builds a snapshot from normalized content.
    /// - Parameters:
    ///   - document: The URI of the presented document.
    ///   - revision: The source revision `content` was normalized from.
    ///   - content: The normalized document.
    ///   - origins: The normalizer's origins for `content`, one per block; missing entries
    ///     leave blocks without source mappings.
    ///   - diagnostics: Diagnostics to report with the snapshot.
    ///   - theme: The rules that resolve every block's and run's style.
    ///   - generation: Which of several presentations of the same revision is newer.
    ///   - transclusions: The blocks to show for a transclusion; empty when its target is
    ///     unavailable. They are shown read-only, styled with the same theme.
    public init(
        document: URL,
        revision: SourceRevision,
        content: Document,
        origins: [BlockOrigin],
        diagnostics: [Diagnostic] = [],
        theme: Theme = Theme(),
        generation: Int = 0,
        transclusions: (TransclusionBlock) -> [Block] = { _ in return [] }
    ) {
        let result = NormalizationResult(document: content, diagnostics: diagnostics, origins: origins)
        let normalized = NormalizedSegment(
            start: .start, end: .start, dependencyEnd: nil, carriesState: false, hasContent: true, isHeader: true, result: result)
        let segment = withoutActuallyEscaping(transclusions) { transclusions in
            return PresentationSegment(normalized, theme: theme, transclusions: transclusions)
        }
        self.init(document: document, revision: revision, generation: generation, segments: [segment], startLine: 1, basis: nil, derivation: nil)
    }

    /// A snapshot of analyzed segments, which start at offset 0 and `startLine`.
    init(
        document: URL,
        revision: SourceRevision,
        generation: Int,
        segments: [PresentationSegment],
        startLine: Int,
        basis: SnapshotBasis?,
        derivation: SnapshotDerivation?
    ) {
        var starts: [SegmentStart] = []
        starts.reserveCapacity(segments.count + 1)
        var start = SegmentStart(offset: 0, line: startLine, block: 0)
        var header = Document()
        for segment in segments {
            starts.append(start)
            start.offset += segment.length
            start.line += segment.lineBreaks
            start.block += segment.blocks.count
            if segment.isHeader == true {
                header.id = header.id ?? segment.header.id
                header.metadata.fields.merge(segment.header.metadata.fields) { _, later in
                    return later
                }
            }
        }
        starts.append(start)
        self.document = document
        self.revision = revision
        self.segments = segments
        self.starts = starts
        self.header = header
        self.generation = generation
        self.basis = basis
        self.derivation = derivation
    }

    /// The number of blocks.
    public var blockCount: Int {
        return self.starts[self.starts.count - 1].block
    }

    /// The block at `index`, or `nil` outside the snapshot.
    public func block(at index: Int) -> PresentationBlock? {
        guard index >= 0, index < self.blockCount else {
            return nil
        }
        let segment = self.segmentIndex { $0.block <= index }
        let block = self.segments[segment].blocks[index - self.starts[segment].block]
        let shift = self.shift(of: segment)
        return shift.isZero == true ? block : block.shifted(by: shift.offset)
    }

    /// All blocks, in reading order; built on each read.
    public var blocks: [PresentationBlock] {
        var blocks: [PresentationBlock] = []
        blocks.reserveCapacity(self.blockCount)
        for (index, segment) in self.segments.enumerated() {
            let shift = self.shift(of: index)
            blocks += shift.isZero == true ? segment.blocks : segment.blocks.map { $0.shifted(by: shift.offset) }
        }
        return blocks
    }

    /// The semantic content the blocks show; built on each read.
    public var content: Document {
        var content = self.header
        for (index, segment) in self.segments.enumerated() {
            let shift = self.shift(of: index)
            content.blocks += shift.isZero == true ? segment.content : segment.content.map { $0.shifted(by: shift) }
        }
        return content
    }

    /// Parser and normalizer diagnostics for this revision, segment by segment; built on
    /// each read.
    public var diagnostics: [Diagnostic] {
        var diagnostics: [Diagnostic] = []
        for (index, segment) in self.segments.enumerated() {
            let shift = self.shift(of: index)
            diagnostics += shift.isZero == true ? segment.diagnostics : segment.diagnostics.map { $0.shifted(by: shift) }
        }
        return diagnostics
    }

    /// How far the segment at `index` moved since it was analyzed.
    func shift(of index: Int) -> SourceShift {
        let start = self.starts[index]
        return SourceShift(from: self.segments[index].base, to: SourceLocation(utf8Offset: start.offset, line: start.line, column: 1))
    }

    /// The last segment whose start satisfies `isAtOrBefore`, which must hold for a prefix
    /// of the segments, including the first.
    func segmentIndex(where isAtOrBefore: (SegmentStart) -> Bool) -> Int {
        var low = 0
        var high = self.segments.count - 1
        while low < high {
            let middle = (low + high + 1) / 2
            if isAtOrBefore(self.starts[middle]) == true {
                low = middle
            }
            else {
                high = middle - 1
            }
        }
        return low
    }

    public static func == (lhs: PresentationSnapshot, rhs: PresentationSnapshot) -> Bool {
        return lhs.document == rhs.document && lhs.revision == rhs.revision && lhs.blocks == rhs.blocks && lhs.content == rhs.content
            && lhs.diagnostics == rhs.diagnostics
    }
}
