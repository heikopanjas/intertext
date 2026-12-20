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
}
