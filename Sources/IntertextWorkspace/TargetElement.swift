import IntertextCore
import IntertextIndex

/// A heading or block in one file, identified by its span, or with no span the whole
/// document; used to assign one ID per element while planning, however many links point at
/// it.
struct TargetElement: Sendable, Hashable {
    var file: FileKey
    var span: SourceSpan?
    var isListItem: Bool
}
