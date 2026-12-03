import Foundation
import SquidCore
import SquidStyle

/// What a frontend renders for one revision of a document: flat blocks of styled runs, each
/// run mapped back to the source.
///
/// A snapshot is an immutable value tied to the revision it was built from. Squid stops
/// here: wrapping, layout, hit testing, and drawing belong to the frontend, which maps the
/// positions it works with back to source offsets through ``sourceOffset(at:affinity:)``.
public struct PresentationSnapshot: Sendable, Equatable {
    /// The URI of the presented document.
    public let document: URL
    /// The source revision the snapshot was built from.
    public let revision: SourceRevision
    /// The semantic content the blocks show.
    public let content: Document
    public let blocks: [PresentationBlock]
    /// Parser and normalizer diagnostics for this revision.
    public let diagnostics: [Diagnostic]

    /// Builds a snapshot from normalized content.
    /// - Parameters:
    ///   - document: The URI of the presented document.
    ///   - revision: The source revision `content` was normalized from.
    ///   - content: The normalized document.
    ///   - origins: The normalizer's origins for `content`, one per block; missing entries
    ///     leave blocks without source mappings.
    ///   - diagnostics: Diagnostics to report with the snapshot.
    ///   - theme: The rules that resolve every block's and run's style.
    ///   - transclusions: The blocks to show for a transclusion; empty when its target is
    ///     unavailable. They are shown read-only, styled with the same theme.
    public init(
        document: URL,
        revision: SourceRevision,
        content: Document,
        origins: [BlockOrigin],
        diagnostics: [Diagnostic] = [],
        theme: Theme = Theme(),
        transclusions: (TransclusionBlock) -> [Block] = { _ in return [] }
    ) {
        let blocks = withoutActuallyEscaping(transclusions) { transclusions in
            var builder = PresentationBuilder(theme: theme, transclusions: transclusions)
            builder.add(content.blocks, styles: theme.resolve(content).blocks, origins: origins, containers: [], isGenerated: false)
            return builder.blocks
        }
        self.init(document: document, revision: revision, content: content, blocks: blocks, diagnostics: diagnostics)
    }

    /// A snapshot of blocks built elsewhere.
    init(document: URL, revision: SourceRevision, content: Document, blocks: [PresentationBlock], diagnostics: [Diagnostic]) {
        self.document = document
        self.revision = revision
        self.content = content
        self.blocks = blocks
        self.diagnostics = diagnostics
    }
}
