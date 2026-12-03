import SquidCore

extension PresentationSnapshot {

    /// The source offset of a presentation position, or `nil` where the position has no
    /// source: outside the snapshot's blocks, in generated content, or in a run without
    /// origins. A frontend edits only where this answers.
    ///
    /// Where the position touches two runs, such as the end of `hello` and the start of
    /// ` world` in `**hello** world`, `affinity` picks one: `.preceding` gives the offset
    /// inside the `**`, `.following` the one after it.
    public func sourceOffset(at position: PresentationPosition, affinity: MappingAffinity = .preceding) -> Int? {
        guard self.blocks.indices.contains(position.block) == true else {
            return nil
        }
        let offset = position.offset
        let candidates = self.blocks[position.block].origins.filter { $0.text.lowerBound <= offset && offset <= $0.text.upperBound }
        guard let origin = affinity == .preceding ? candidates.first : candidates.last else {
            return nil
        }
        if origin.mapsEveryOffset == true {
            return origin.source.lowerBound + offset - origin.text.lowerBound
        }
        return offset == origin.text.lowerBound ? origin.source.lowerBound : origin.source.upperBound
    }

    /// The presentation position of a source offset, or `nil` when no block shows it, such as
    /// a blank line or a keyword line.
    ///
    /// An offset in hidden markup, such as inside the `**` of `**hello**`, moves to the end of
    /// the preceding run or the start of the following one, as `affinity` says. So does an
    /// offset between the CR and LF of a terminator normalized to LF.
    public func position(forSource offset: Int, affinity: MappingAffinity = .preceding) -> PresentationPosition? {
        guard let index = self.blocks.firstIndex(where: { $0.source.map { $0.lowerBound <= offset && offset <= $0.upperBound } == true }) else {
            return nil
        }
        let block = self.blocks[index]
        let origins = block.origins
        let matches = origins.filter { $0.source.lowerBound <= offset && offset <= $0.source.upperBound }
        if let origin = affinity == .preceding ? matches.first : matches.last {
            return PresentationPosition(block: index, offset: Self.textOffset(of: offset, in: origin, affinity: affinity))
        }
        // Hidden markup: snap to the nearest run on the chosen side.
        if affinity == .preceding {
            let before = origins.last { $0.source.upperBound < offset }
            return PresentationPosition(block: index, offset: before?.text.upperBound ?? 0)
        }
        let after = origins.first { $0.source.lowerBound > offset }
        return PresentationPosition(block: index, offset: after?.text.lowerBound ?? block.text.utf8.count)
    }

    /// The text offset of source `offset`, which lies in `origin`'s source range.
    private static func textOffset(of offset: Int, in origin: TextOrigin, affinity: MappingAffinity) -> Int {
        if origin.mapsEveryOffset == true {
            return origin.text.lowerBound + offset - origin.source.lowerBound
        }
        switch offset {
            case origin.source.lowerBound:
                return origin.text.lowerBound
            case origin.source.upperBound:
                return origin.text.upperBound
            default:
                return affinity == .preceding ? origin.text.lowerBound : origin.text.upperBound
        }
    }
}
