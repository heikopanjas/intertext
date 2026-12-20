import Foundation
import IntertextCore

/// What a link or transclusion resolves to. Links and transclusions share this one type.
public enum LinkTarget: Sendable, Equatable {
    case document(DocumentRef)
    /// A heading with a stable ID; the document is where it currently lives.
    case section(DocumentRef, HeadingID)
    /// A heading named by slug, title, or `CUSTOM_ID`, or an org block named by `#+NAME:`.
    case anchor(DocumentRef, Anchor)
    case fragment(DocumentRef, FragmentID)
    case url(URL)
    case unresolved(UnresolvedReason)

    /// The file the target lives in; `nil` for URLs and unresolved targets.
    public var file: FileKey? {
        switch self {
            case .document(let document):
                return document.file
            case .section(let document, _):
                return document.file
            case .anchor(let document, _):
                return document.file
            case .fragment(let document, _):
                return document.file
            case .url:
                return nil
            case .unresolved:
                return nil
        }
    }
}
