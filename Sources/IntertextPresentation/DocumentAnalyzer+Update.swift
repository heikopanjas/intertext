import IntertextCore
import IntertextNormalize
import IntertextText

/// Incremental analysis: after an edit, only the segments it can affect are analyzed again.
extension DocumentAnalyzer {
    /// The presentation of `document`, derived from `snapshot` of an earlier revision and the
    /// changes made since.
    ///
    /// Only the segments whose parse read the changed text are parsed again, starting at the
    /// first of them and stopping as soon as the new parse ends where an old segment started,
    /// past the change. Every other segment is kept and only moves. The result equals
    /// ``analyze(_:)`` of `document`, which this falls back to when the snapshot can't be
    /// updated: for plain text, code, and unknown formats, for a change to the document's
    /// header (front matter, the org file-level drawer, or a keyword that sets metadata) or
    /// to its first segment, for a snapshot of another theme, format, or ``generation``, and
    /// when `changes` don't lead from the snapshot's text to the document's. The snapshot
    /// keeps its text, so that is checked, not assumed: wrong changes cost time, never the
    /// result.
    /// - Parameters:
    ///   - snapshot: The presentation of an earlier revision of the same document.
    ///   - document: The document now.
    ///   - changes: The replacements of every change since the snapshot's revision, one
    ///     array per change in the order applied, each in the coordinates of the text before
    ///     it, such as the `replacements` of the editing session's `DocumentChange`s.
    /// - Returns: The new presentation, which a ``PresentationTracker`` reports as replacing
    ///   only the blocks that changed.
    public func update(_ snapshot: PresentationSnapshot, to document: SourceDocument, through changes: [[TextReplacement]]) -> PresentationSnapshot {
        let basis = self.basis(of: document)
        let isPossible =
            snapshot.document == document.identity.uri && snapshot.generation == self.generation
            && document.revision.value - snapshot.revision.value == changes.count && Self.isIncremental(document.identity.format) == true
        guard isPossible == true, let old = snapshot.basis, old.isCompatible(with: basis) == true,
            let range = ChangedRange(oldLength: old.text.utf8Count, newLength: document.text.utf8Count, changes: changes),
            range.isConfirmed(by: old.text, and: document.text) == true
        else {
            return self.analyze(document)
        }
        guard range.start < range.oldEnd || range.start < range.newEnd else {
            let derivation = SnapshotDerivation(previousRevision: snapshot.revision, removedBlocks: 0 ..< 0, insertedBlocks: 0 ..< 0)
            return PresentationSnapshot(
                document: snapshot.document, revision: document.revision, generation: self.generation, segments: snapshot.segments, startLine: 1, basis: basis,
                derivation: derivation)
        }
        return self.reanalyze(snapshot, document: document, range: range) ?? self.analyze(document)
    }

    /// Whether `format` is parsed in segments.
    private static func isIncremental(_ format: SourceFormat) -> Bool {
        switch format {
            case .org:
                return true
            case .markdown:
                return true
            default:
                return false
        }
    }

    /// The snapshot with the segments `range` affects analyzed again; `nil` when that needs
    /// a full analysis.
    private func reanalyze(_ snapshot: PresentationSnapshot, document: SourceDocument, range: ChangedRange) -> PresentationSnapshot? {
        let segments = snapshot.segments
        let starts = snapshot.starts
        // The first segment whose parse read up to the change; the last one always did.
        let first = segments.indices.first { index in
            guard let lookahead = segments[index].lookahead else {
                return true
            }
            return starts[index + 1].offset + lookahead >= range.start
        }
        // Parsing can start again only after content, where org has no file-level drawer
        // and Markdown no front matter.
        guard let first, segments[..<first].contains(where: \.hasContent) == true else {
            return nil
        }
        let start = starts[first]
        let location = SourceLocation(utf8Offset: start.offset, line: start.line, column: 1)
        let lastChanged = snapshot.segmentIndex { $0.offset <= range.oldEnd }
        // The window doubles until the new parse meets the old segments; a window that
        // reaches the end of the text always does.
        var extra = 2
        var found: (parsed: [NormalizedSegment], count: Int, resumed: Int) = ([], 0, -1)
        while found.resumed < 0 {
            let end = min(lastChanged + extra, segments.count - 1) + 1
            let windowEnd = starts[end].offset + range.delta
            let text = document.text.string(in: start.offset ..< windowEnd)
            let parsed = self.segments(of: text, format: document.identity.format, startingAt: location)
            if let (count, resumed) = Self.resynchronization(of: parsed, in: snapshot, range: range, windowEnd: end) {
                found = (parsed, count, resumed)
            }
            extra *= 2
        }
        let fresh = found.parsed[..<found.count]
        guard fresh.contains(where: \.isHeader) == false, segments[first ..< found.resumed].contains(where: \.isHeader) == false else {
            return nil
        }
        return self.replacing(first ..< found.resumed, in: snapshot, with: fresh.map(self.presentationSegment), document: document)
    }

    private func segments(of text: String, format: SourceFormat, startingAt location: SourceLocation) -> [NormalizedSegment] {
        if format == .org {
            return Normalizer().segments(org: text, startingAt: location, resuming: true)
        }
        return Normalizer().segments(markdown: text, startingAt: location, resuming: true)
    }

    /// Where the new parse meets the old segments again: how many parsed segments to keep,
    /// and the old segment that follows them. `nil` when a segment read past the parsed
    /// text, which ends at old segment `windowEnd`, and may change with more text.
    ///
    /// The parsed text is never empty: it holds the unchanged text between the first
    /// segment parsed again and the change. Its last segment ends with it, past the change,
    /// so it meets the old segments there unless an earlier segment already does.
    private static func resynchronization(
        of parsed: [NormalizedSegment],
        in snapshot: PresentationSnapshot,
        range: ChangedRange,
        windowEnd: Int
    ) -> (Int, Int)? {
        let reachesEnd = windowEnd == snapshot.segments.count
        let isComplete = { (segment: NormalizedSegment) -> Bool in
            return reachesEnd == true || (segment.dependencyEnd != nil && segment.carriesState == false)
        }
        for index in 0 ..< parsed.count - 1 {
            let segment = parsed[index]
            guard isComplete(segment) == true else {
                return nil
            }
            let oldOffset = segment.end.utf8Offset - range.delta
            let resumed = snapshot.segmentIndex { $0.offset <= oldOffset }
            if segment.end.utf8Offset >= range.newEnd, snapshot.starts[resumed].offset == oldOffset {
                return (index + 1, resumed)
            }
        }
        guard isComplete(parsed[parsed.count - 1]) == true else {
            return nil
        }
        return (parsed.count, windowEnd)
    }

    /// `snapshot` with the segments in `replaced` swapped for `fresh` ones, reporting the
    /// blocks that differ.
    private func replacing(_ replaced: Range<Int>, in snapshot: PresentationSnapshot, with fresh: [PresentationSegment], document: SourceDocument) -> PresentationSnapshot {
        let old = snapshot.segments[replaced].flatMap { $0.blocks.map(\.rebased) }
        let new = fresh.flatMap { $0.blocks.map(\.rebased) }
        var prefix = 0
        while prefix < min(old.count, new.count), old[prefix] == new[prefix] {
            prefix += 1
        }
        var suffix = 0
        while suffix < min(old.count, new.count) - prefix, old[old.count - 1 - suffix] == new[new.count - 1 - suffix] {
            suffix += 1
        }
        let first = snapshot.starts[replaced.lowerBound].block
        let derivation = SnapshotDerivation(
            previousRevision: snapshot.revision, removedBlocks: first + prefix ..< first + old.count - suffix,
            insertedBlocks: first + prefix ..< first + new.count - suffix)
        // The explicit type and the second Array(...) keep Xcode's build system from finding the expression ambiguous between
        // Array and ArraySlice; SwiftPM's command line accepts it either way.
        let segments: [PresentationSegment] = Array(snapshot.segments[..<replaced.lowerBound]) + fresh + Array(snapshot.segments[replaced.upperBound...])
        return PresentationSnapshot(
            document: snapshot.document, revision: document.revision, generation: self.generation, segments: segments, startLine: snapshot.starts[0].line,
            basis: self.basis(of: document), derivation: derivation)
    }
}
