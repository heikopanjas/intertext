/// A normalized fenced or indented code block.
public struct CodeBlock: Sendable, Equatable {
    public var language: String?
    /// The verbatim text following the opening fence or `#+BEGIN_SRC`, including the
    /// language token (e.g. `"swift :results none"`, `"js"`). `nil` when absent.
    public var info: String?
    public var text: String
    /// org's `#+NAME:` label, a local anchor for `::name` links. `nil` when absent.
    public var name: String?
    /// The block's stable fragment ID (org `#+ATTR_INTERTEXT: :id`, Markdown `<!-- id: … -->`).
    /// `nil` when absent or unusable.
    public var id: String?
    public var span: SourceSpan?

    public init(
        language: String? = nil,
        info: String? = nil,
        text: String,
        name: String? = nil,
        id: String? = nil,
        span: SourceSpan? = nil
    ) {
        self.language = language
        self.info = info
        self.text = text
        self.name = name
        self.id = id
        self.span = span
    }
}
