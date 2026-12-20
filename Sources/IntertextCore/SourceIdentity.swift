import Foundation

/// What a source document is, independently of its text: where it lives and how to read it.
public struct SourceIdentity: Sendable, Equatable {
    /// The document's URI. The caller chooses it; Intertext never opens it.
    public var uri: URL
    public var format: SourceFormat
    /// The programming language of a source-code document, such as `swift`. `nil` for prose
    /// formats and plain text.
    public var language: String?

    public init(uri: URL, format: SourceFormat, language: String? = nil) {
        self.uri = uri
        self.format = format
        self.language = language
    }
}
