import IntertextCore

extension Normalizer {

    /// The origins of `source`'s normalized form, where `source` starts at UTF-8 offset
    /// `offset` in the document: each line loses up to `indentation` leading spaces, as
    /// `strippingLeadingSpaces(upTo:)` removes them, and each terminator becomes one LF, as
    /// `normalizeLineEndings(_:)` does.
    static func lineOrigins(_ source: some StringProtocol, at offset: Int, stripping indentation: Int = 0) -> [TextOrigin] {
        return Self.lineOrigins(source, at: offset) { _, line in
            return min(line.leadingSpaceCount, indentation)
        }
    }

    /// The origins of prose `source` normalized by `normalizeProse(_:startsLine:)`, where
    /// `source` starts at UTF-8 offset `offset` in the document.
    static func proseOrigins(_ source: some StringProtocol, at offset: Int, startsLine: Bool) -> [TextOrigin] {
        return Self.lineOrigins(source, at: offset) { index, line in
            return Self.proseIndentation(line, index: index, startsLine: startsLine)
        }
    }

    /// The spaces and tabs that prose drops from the start of line `index`: all of them on
    /// every line after the first, and on the first only when it starts a source line.
    static func proseIndentation(_ line: SourceLine, index: Int, startsLine: Bool) -> Int {
        if index == 0, startsLine == false {
            return 0
        }
        return line.text.prefix { $0 == " " || $0 == "\t" }.count
    }

    /// The origin of `text`, copied unchanged from UTF-8 offset `offset`.
    static func verbatimOrigins(_ text: String, at offset: Int) -> [TextOrigin] {
        var origins: [TextOrigin] = []
        let length = text.utf8.count
        Self.append(TextOrigin(text: 0 ..< length, source: offset ..< offset + length), to: &origins)
        return origins
    }

    /// Each line of `source` loses the first `dropped(index, line)` bytes, which must be
    /// single-byte characters, and each terminator becomes one LF.
    private static func lineOrigins(_ source: some StringProtocol, at offset: Int, dropping dropped: (Int, SourceLine) -> Int) -> [TextOrigin] {
        var origins: [TextOrigin] = []
        var text = 0
        for (index, line) in SourceLine.split(String(source)).enumerated() {
            let start = offset + line.span.start.utf8Offset + dropped(index, line)
            let end = offset + line.span.end.utf8Offset
            Self.append(TextOrigin(text: text ..< text + end - start, source: start ..< end), to: &origins)
            text += end - start
            if line.terminator.isEmpty == false {
                Self.append(TextOrigin(text: text ..< text + 1, source: end ..< offset + line.fullSpan.end.utf8Offset), to: &origins)
                text += 1
            }
        }
        return origins
    }

    /// Appends `origin`, merging it into the last origin when both map every offset and
    /// continue each other. Empty origins are left out.
    private static func append(_ origin: TextOrigin, to origins: inout [TextOrigin]) -> Void {
        guard origin.text.isEmpty == false else {
            return
        }
        if let last = origins.last, last.mapsEveryOffset == true, origin.mapsEveryOffset == true, last.source.upperBound == origin.source.lowerBound {
            origins[origins.count - 1] = TextOrigin(text: last.text.lowerBound ..< origin.text.upperBound, source: last.source.lowerBound ..< origin.source.upperBound)
            return
        }
        origins.append(origin)
    }
}
