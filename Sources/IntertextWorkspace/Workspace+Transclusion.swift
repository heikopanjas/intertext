import IntertextCore
import IntertextIndex

/// Transclusion expansion: resolve, select, re-parse, and expand nested transclusions.
extension Workspace {
    /// Expands `transclusion`, written in `file`, from the target's current source.
    ///
    /// The steps run in a fixed order: take the target's content (a whole document, a
    /// heading's subtree, or one block), drop the heading line for `only-contents`, keep the
    /// requested `lines`, parse the result in the target's format, then expand nested
    /// transclusions and apply the display mode. An excerpt expands only the nested
    /// transclusions it gets to. Cycle detection tracks the targets on the current expansion
    /// path, so two different fragments of one document aren't a cycle.
    /// - Parameters:
    ///   - transclusion: A transclusion block from `file`'s document.
    ///   - file: The file the transclusion is written in; its paths resolve from there.
    ///   - depthLimit: How many transclusions may nest; deeper ones aren't expanded.
    ///   - displayMode: The display mode for each transclusion, top-level and nested; by
    ///     default the mode written in the source, else `.full`. Pass the style engine's
    ///     resolved mode to honor theme rules.
    /// - Returns: The expansion, with nested expansions.
    public func expand(
        _ transclusion: TransclusionBlock,
        in file: FileKey,
        depthLimit: Int = 8,
        displayMode: (TransclusionBlock) -> TransclusionDisplayMode = { $0.displayMode ?? .full }
    ) -> TransclusionExpansion {
        var budget = Self.unlimited
        return self.expand(transclusion, in: file, path: [], depthLimit: depthLimit, budget: &budget, displayMode: displayMode)
    }

    // `budget` is how many grapheme clusters of visible text the transclusions around this one
    // still have room for. What this one shows is taken off it.
    private func expand(
        _ transclusion: TransclusionBlock,
        in file: FileKey,
        path: [LinkTarget],
        depthLimit: Int,
        budget: inout Int,
        displayMode: (TransclusionBlock) -> TransclusionDisplayMode
    ) -> TransclusionExpansion {
        let mode = displayMode(transclusion)
        let resolution = transclusion.link.address.map { self.index.resolve($0, from: file) } ?? (.unresolved(.notFound), nil)
        var expansion = TransclusionExpansion(target: resolution.target, status: .expanded, displayMode: mode)

        // Every resolved target lives in an indexed file, and every indexed file is in the
        // workspace, so only unresolved targets and URLs end up here.
        guard let targetFile = resolution.target.file, let target = self.files[targetFile] else {
            if case .unresolved(let reason) = resolution.target {
                expansion.status = .unresolved(reason)
                return expansion
            }
            expansion.status = .externalURL
            expansion.diagnostics = [Diagnostic(severity: .warning, message: "a transclusion of an external URL isn't expanded; it renders as a link", span: transclusion.span)]
            return expansion
        }
        guard path.contains(resolution.target) == false else {
            expansion.status = .cycle
            expansion.diagnostics = [Diagnostic(severity: .warning, message: "transclusion cycle: the target is already being expanded; it renders as a link", span: transclusion.span)]
            return expansion
        }
        guard path.count < depthLimit else {
            expansion.status = .depthLimit
            expansion.diagnostics = [Diagnostic(severity: .warning, message: "transclusions nest deeper than \(depthLimit); this one renders as a link", span: transclusion.span)]
            return expansion
        }

        let text = Self.selectedText(of: target, at: resolution.span, selection: transclusion.selection)
        var blocks = Self.normalize(target.tree.reparsed(text)).document.blocks
        func expandNested(_ nested: TransclusionBlock, budget: inout Int) -> TransclusionExpansion {
            return self.expand(nested, in: targetFile, path: path + [resolution.target], depthLimit: depthLimit, budget: &budget, displayMode: displayMode)
        }
        let limit = Self.limit(of: mode, within: budget, blocks: &blocks)
        guard limit < Self.unlimited else {
            expansion.blocks = blocks
            expansion.nested = Self.transclusions(in: blocks).map { nested in
                var unlimited = Self.unlimited
                return expandNested(nested, budget: &unlimited)
            }
            return expansion
        }
        var remaining = limit
        (expansion.blocks, expansion.nested) = Self.truncated(blocks, budget: &remaining, expand: expandNested)
        // What is shown here counts for the excerpts around it, too.
        budget -= budget < Self.unlimited ? limit - remaining : 0
        return expansion
    }

    /// How much visible text `mode` has room for within `budget`. An excerpt without a length
    /// is its first block, to which `blocks` is reduced.
    private static func limit(of mode: TransclusionDisplayMode, within budget: Int, blocks: inout [Block]) -> Int {
        guard case .excerpt(let maxLength) = mode else {
            return budget
        }
        guard let maxLength else {
            blocks = Array(blocks.prefix(1))
            return budget
        }
        return min(maxLength, budget)
    }

    /// The target's selected source text: the content at `span` (or the whole document when
    /// `span` is `nil`), without the heading line for `only-contents`, restricted to `lines`.
    private static func selectedText(of file: WorkspaceFile, at span: SourceSpan?, selection: TransclusionSelection) -> String {
        let content = Self.contentRange(at: span, in: file.document)
        let bytes = file.tree.source.utf8.dropFirst(content.range.lowerBound).prefix(content.range.count)
        var lines = SourceLine.split(String(decoding: bytes, as: UTF8.self))
        if selection.omitsHeadingLine == true, content.isHeading == true {
            lines.removeFirst()
        }
        if let range = selection.lines {
            lines = Array(lines.dropFirst(range.lowerBound - 1).prefix(range.count))
        }
        return lines.map { String($0.text + $0.terminator) }.joined()
    }

    /// The UTF-8 range of the content at `span`: a heading's subtree, up to the next heading at
    /// the same or a higher level; any other block alone; or, for `nil`, every block.
    private static func contentRange(at span: SourceSpan?, in document: Document) -> (range: Range<Int>, isHeading: Bool) {
        guard let span else {
            let spans = document.blocks.compactMap(\.span)
            guard let first = spans.first, let last = spans.last else {
                return (0 ..< 0, false)
            }
            return (first.start.utf8Offset ..< last.end.utf8Offset, false)
        }
        var level: Int?
        var end = span.end.utf8Offset
        for block in document.blocks {
            guard let blockSpan = block.span, blockSpan.start.utf8Offset >= span.start.utf8Offset else {
                continue
            }
            if blockSpan.start == span.start {
                if case .heading(let heading) = block {
                    level = heading.level
                }
                continue
            }
            guard let level else {
                break
            }
            if case .heading(let heading) = block, heading.level <= level {
                break
            }
            end = blockSpan.end.utf8Offset
        }
        return (span.start.utf8Offset ..< end, level != nil)
    }

    /// Every transclusion block in `blocks`, depth-first in document order.
    static func transclusions(in blocks: [Block]) -> [TransclusionBlock] {
        var found: [TransclusionBlock] = []
        for block in blocks {
            switch block {
                case .transclusion(let transclusion):
                    found.append(transclusion)
                case .list(let list):
                    for item in list.items {
                        found += Self.transclusions(in: item.blocks)
                    }
                case .quote(let quoted):
                    found += Self.transclusions(in: quoted)
                default:
                    continue
            }
        }
        return found
    }
}
