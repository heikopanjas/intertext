extension [Inline] {
    /// The text a reader sees: text runs, inline code, link labels, and image alt text, with
    /// line breaks as spaces and raw inlines left out, such as for slugs, titles, labels, and
    /// search.
    public var plainText: String {
        var result = ""
        for inline in self {
            switch inline {
                case .text(let text):
                    result += text
                case .code(let code):
                    result += code
                case .emphasis(let children):
                    result += children.plainText
                case .strong(let children):
                    result += children.plainText
                case .underline(let children):
                    result += children.plainText
                case .strikethrough(let children):
                    result += children.plainText
                case .link(let link):
                    result += link.label.plainText
                case .image(let image):
                    result += image.altText.plainText
                case .lineBreak:
                    result += " "
                case .raw:
                    continue
            }
        }
        return result
    }
}
