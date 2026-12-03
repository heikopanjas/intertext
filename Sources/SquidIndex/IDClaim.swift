import SquidCore

/// One claim on an ID in the shared namespace: by a document, or by one of its headings.
enum IDClaim: Sendable, Hashable {
    case document(FileKey)
    case heading(FileKey, ordinal: Int, span: SourceSpan?)

    var file: FileKey {
        switch self {
            case .document(let file):
                return file
            case .heading(let file, _, _):
                return file
        }
    }
}
