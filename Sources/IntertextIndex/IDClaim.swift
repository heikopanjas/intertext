import IntertextCore

/// One claim on an ID in the shared namespace: by a document, or by one of its headings or
/// fragments.
enum IDClaim: Sendable, Hashable {
    case document(FileKey)
    case heading(FileKey, ordinal: Int, span: SourceSpan?)
    case fragment(FileKey, ordinal: Int, span: SourceSpan?)

    var file: FileKey {
        switch self {
            case .document(let file):
                return file
            case .heading(let file, _, _):
                return file
            case .fragment(let file, _, _):
                return file
        }
    }

    /// The span of the claiming heading or block; `nil` for a document.
    var span: SourceSpan? {
        switch self {
            case .document:
                return nil
            case .heading(_, _, let span):
                return span
            case .fragment(_, _, let span):
                return span
        }
    }
}
