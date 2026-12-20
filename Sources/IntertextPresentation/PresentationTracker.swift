import Foundation
import IntertextCore

/// Keeps the current presentation of one document and accepts finished analysis only when
/// it is newer.
///
/// Analysis runs in the background while editing continues, so results can arrive late and
/// out of order. The tracker shows the newest result it has received and never lets an
/// older one replace it. While the source has moved past the shown revision, ``isCurrent``
/// is `false` and the frontend should treat the presentation's source mappings as stale.
public struct PresentationTracker: Sendable {
    public let document: URL
    /// The newest presentation accepted, if any.
    public private(set) var presentation: PresentationSnapshot?
    /// The newest source revision the tracker knows of.
    public private(set) var sourceRevision: SourceRevision?

    public init(document: URL) {
        self.document = document
    }

    /// `true` when the presentation shows the newest known source revision.
    public var isCurrent: Bool {
        return self.presentation != nil && self.presentation?.revision == self.sourceRevision
    }

    /// Records that the source reached `revision`, typically when an edit is reported and its
    /// analysis is requested. Older revisions are ignored.
    public mutating func sourceChanged(to revision: SourceRevision) -> Void {
        if self.sourceRevision.map({ revision > $0 }) != false {
            self.sourceRevision = revision
        }
    }

    /// Offers a finished presentation. Returns the update when it replaces the shown one, or
    /// `nil` when it is for another document or not newer than the shown one.
    public mutating func offer(_ snapshot: PresentationSnapshot) -> PresentationUpdate? {
        guard snapshot.document == self.document, self.presentation.map({ snapshot.revision > $0.revision }) != false else {
            return nil
        }
        let previous = self.presentation
        self.presentation = snapshot
        self.sourceChanged(to: snapshot.revision)
        // An incremental update already knows which blocks it replaced.
        if let derivation = snapshot.derivation, derivation.previousRevision == previous?.revision {
            return PresentationUpdate(
                document: self.document, previousRevision: derivation.previousRevision, revision: snapshot.revision, removedBlocks: derivation.removedBlocks,
                insertedBlocks: derivation.insertedBlocks)
        }
        let old = (previous?.blocks ?? []).map(\.rebased)
        let new = snapshot.blocks.map(\.rebased)
        var prefix = 0
        while prefix < min(old.count, new.count), old[prefix] == new[prefix] {
            prefix += 1
        }
        var suffix = 0
        while suffix < min(old.count, new.count) - prefix, old[old.count - 1 - suffix] == new[new.count - 1 - suffix] {
            suffix += 1
        }
        return PresentationUpdate(
            document: self.document, previousRevision: previous?.revision, revision: snapshot.revision, removedBlocks: prefix ..< old.count - suffix,
            insertedBlocks: prefix ..< new.count - suffix)
    }
}
