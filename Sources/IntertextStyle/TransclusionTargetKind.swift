import IntertextCore

/// What a transclusion targets, for `.transclusion` style rules.
public enum TransclusionTargetKind: Sendable, Hashable {
    case document
    /// A heading and its subtree, by ID or anchor.
    case section
    /// A block with a fragment ID or an org `#+NAME:` label.
    case fragment

    /// The kind `transclusion`'s link spells, without asking the index: a path without an
    /// anchor is a document, a `#+NAME:` anchor a fragment, any other anchor a section. An
    /// `id:` link can name any kind, so it counts as a document; callers with an index should
    /// pass the resolved kind instead.
    /// - Parameter transclusion: A transclusion block.
    /// - Returns: The kind its link syntax implies.
    public static func spelled(by transclusion: TransclusionBlock) -> TransclusionTargetKind {
        switch transclusion.link.address {
            case .path(_, let anchor):
                return Self.kind(of: anchor)
            case .anchor(let anchor):
                return Self.kind(of: anchor)
            default:
                return .document
        }
    }

    private static func kind(of anchor: Anchor?) -> TransclusionTargetKind {
        guard let anchor else {
            return .document
        }
        if case .name = anchor {
            return .fragment
        }
        return .section
    }
}
