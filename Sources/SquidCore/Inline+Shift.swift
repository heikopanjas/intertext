extension Inline {
    /// This inline with every source position in it moved by `shift`.
    package func shifted(by shift: SourceShift) -> Inline {
        switch self {
            case .text:
                return self
            case .code:
                return self
            case .emphasis(let children):
                return .emphasis(children.map { $0.shifted(by: shift) })
            case .strong(let children):
                return .strong(children.map { $0.shifted(by: shift) })
            case .underline(let children):
                return .underline(children.map { $0.shifted(by: shift) })
            case .strikethrough(let children):
                return .strikethrough(children.map { $0.shifted(by: shift) })
            case .link(let link):
                return .link(link.shifted(by: shift))
            case .image(var image):
                image.altText = image.altText.map { $0.shifted(by: shift) }
                image.span = shift.apply(to: image.span)
                return .image(image)
            case .lineBreak(let span):
                return .lineBreak(shift.apply(to: span))
            case .raw(var raw):
                raw.span = shift.apply(to: raw.span)
                return .raw(raw)
        }
    }
}
