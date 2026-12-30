/// A programming language Intertext can recognize by file name, and the comment syntax its
/// `intertext-id:` marker uses.
public struct CodeLanguage: Sendable, Hashable {
    /// The language identifier, as language servers name it, such as `swift` or `python`.
    public var id: String
    /// File extensions without the dot, in lowercase, such as `swift` or `py`.
    public var extensions: [String]
    /// Whole file names, such as `Makefile`, for files without a telling extension.
    public var fileNames: [String]
    /// The comment syntax of the ID marker; `nil` for a language without comments, whose
    /// files can't carry an ID.
    public var comment: CommentSyntax?
    /// Whether a new marker may be written into files of the language. Not where the top of a
    /// file isn't code, as in PHP, whose text before `<?php` goes to the reader of the page.
    public var allowsNewMarkers: Bool
    /// What a line starts with that has to stay the first one, in lowercase and without spaces,
    /// such as the tools version of a Swift package. Files that have one get no new marker.
    public var firstLinePrefixes: [String]

    public init(
        id: String, extensions: [String] = [], fileNames: [String] = [], comment: CommentSyntax? = nil, allowsNewMarkers: Bool = true, firstLinePrefixes: [String] = []
    ) {
        self.id = id
        self.extensions = extensions
        self.fileNames = fileNames
        self.comment = comment
        self.allowsNewMarkers = allowsNewMarkers
        self.firstLinePrefixes = firstLinePrefixes
    }
}
