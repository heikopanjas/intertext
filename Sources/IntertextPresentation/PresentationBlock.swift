import IntertextCore
import IntertextStyle

/// One paragraph-level unit of a presentation: a heading, a paragraph, a code block, or
/// another leaf block, with the containers that enclose it.
public struct PresentationBlock: Sendable, Equatable {
    public let kind: PresentationBlockKind
    /// The enclosing structures, outermost first.
    public let containers: [PresentationContainer]
    public let textStyle: TextStyle
    public let blockStyle: BlockStyle
    public let runs: [PresentationRun]
    /// The block's range in the source, or `nil` for generated blocks.
    public let source: Range<Int>?
    /// `true` for transcluded content, which can't be edited in place.
    public let isGenerated: Bool

    public init(
        kind: PresentationBlockKind,
        containers: [PresentationContainer] = [],
        textStyle: TextStyle,
        blockStyle: BlockStyle = BlockStyle(),
        runs: [PresentationRun] = [],
        source: Range<Int>? = nil,
        isGenerated: Bool = false
    ) {
        self.kind = kind
        self.containers = containers
        self.textStyle = textStyle
        self.blockStyle = blockStyle
        self.runs = runs
        self.source = source
        self.isGenerated = isGenerated
    }

    /// The block's text: its runs, concatenated.
    public var text: String {
        return self.runs.map(\.text).joined()
    }

    /// The runs' origins, with text ranges relative to the block's text.
    var origins: [TextOrigin] {
        var origins: [TextOrigin] = []
        var start = 0
        for run in self.runs {
            origins += run.origins.map { TextOrigin(text: $0.text.lowerBound + start ..< $0.text.upperBound + start, source: $0.source) }
            start += run.text.utf8.count
        }
        return origins
    }

    /// This block as if it started at source offset 0, so blocks that an edit elsewhere only
    /// moved compare equal.
    var rebased: PresentationBlock {
        return self.shifted(by: -(self.source?.lowerBound ?? 0))
    }

    /// This block with its source offsets moved by `offset` bytes.
    func shifted(by offset: Int) -> PresentationBlock {
        let runs = self.runs.map { run in
            return PresentationRun(
                text: run.text, textStyle: run.textStyle, decorations: run.decorations,
                origins: run.origins.map { TextOrigin(text: $0.text, source: $0.source.lowerBound + offset ..< $0.source.upperBound + offset) })
        }
        let source = self.source.map { $0.lowerBound + offset ..< $0.upperBound + offset }
        return PresentationBlock(
            kind: self.kind, containers: self.containers, textStyle: self.textStyle, blockStyle: self.blockStyle, runs: runs, source: source, isGenerated: self.isGenerated)
    }
}
