import IntertextCore

extension PresentationSnapshot {

    /// The source offset of a presentation position, or `nil` where the position has no
    /// source: outside the snapshot's blocks, in generated content, or in a run without
    /// origins. A frontend edits only where this answers.
    ///
    /// Where the position touches two runs, such as the end of `hello` and the start of
    /// ` world` in `**hello** world`, `affinity` picks one: `.preceding` gives the offset
    /// inside the `**`, `.following` the one after it.
    public func sourceOffset(at position: PresentationPosition, affinity: MappingAffinity = .preceding) -> Int? {
        guard let block = self.block(at: position.block) else {
            return nil
        }
        let offset = position.offset
        let candidates = block.origins.filter { $0.text.lowerBound <= offset && offset <= $0.text.upperBound }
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
        guard let (index, block) = self.block(showing: offset) else {
            return nil
        }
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

    /// The first block whose source range contains `offset`, with its index. Blocks never
    /// reach past their segment, so only the segment starting at or before `offset` is read.
    private func block(showing offset: Int) -> (Int, PresentationBlock)? {
        guard self.segments.isEmpty == false else {
            return nil
        }
        let segment = self.segmentIndex { $0.offset <= offset }
        let shift = self.shift(of: segment).offset
        for (index, block) in self.segments[segment].blocks.enumerated() {
            if let source = block.source, source.lowerBound + shift <= offset, offset <= source.upperBound + shift {
                return (self.starts[segment].block + index, block.shifted(by: shift))
            }
        }
        return nil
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
