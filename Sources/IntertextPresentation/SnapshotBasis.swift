import IntertextCore
import IntertextStyle
import IntertextText

/// What a snapshot was analyzed from and with. Its segments fit another snapshot only when
/// all of this but the text is the same.
struct SnapshotBasis: Sendable {
    let text: TextSnapshot
    let format: SourceFormat
    let theme: Theme

    /// Whether both were analyzed the same way. The caller's transclusions can't be compared;
    /// the snapshot's generation stands for them.
    func isCompatible(with other: SnapshotBasis) -> Bool {
        return self.format == other.format && self.theme == other.theme
    }
}
