import IntertextCore
import IntertextStyle

/// A stretch of text with one resolved style and one set of decorations.
public struct PresentationRun: Sendable, Equatable {
    public let text: String
    public let textStyle: TextStyle
    public let decorations: [RunDecoration]
    /// Where the run's text came from: text ranges relative to the run, source ranges in
    /// the document. Empty for generated text, such as transcluded content.
    public let origins: [TextOrigin]

    public init(text: String, textStyle: TextStyle, decorations: [RunDecoration] = [], origins: [TextOrigin] = []) {
        self.text = text
        self.textStyle = textStyle
        self.decorations = decorations
        self.origins = origins
    }

    /// Compares the text byte by byte: the origins count its bytes, so another spelling of the
    /// same characters is another run.
    public static func == (left: PresentationRun, right: PresentationRun) -> Bool {
        return left.text.utf8.elementsEqual(right.text.utf8) && left.textStyle == right.textStyle && left.decorations == right.decorations && left.origins == right.origins
    }
}
