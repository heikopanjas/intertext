import IntertextCore

@testable import IntertextText

/// Expected answers for a text, computed the slow, obvious way from a `String`.
struct TextOracle {
    let text: String
    let bytes: [UInt8]
    /// The offset where each line starts; CR, LF, and CRLF each end a line.
    let lineStarts: [Int]
    /// Every location `SourceScanner` stops at, by offset.
    let locations: [Int: SourceLocation]

    init(_ text: String) {
        self.text = text
        self.bytes = Array(text.utf8)
        var starts = [0]
        var index = 0
        while index < self.bytes.count {
            let byte = self.bytes[index]
            index += 1
            if byte == TextMetrics.carriageReturn, index < self.bytes.count, self.bytes[index] == TextMetrics.lineFeed {
                index += 1
            }
            if byte == TextMetrics.carriageReturn || byte == TextMetrics.lineFeed {
                starts.append(index)
            }
        }
        self.lineStarts = starts
        var scanner = SourceScanner(text)
        var locations = [0: scanner.location]
        while scanner.advance() != nil {
            locations[scanner.location.utf8Offset] = scanner.location
        }
        self.locations = locations
    }

    func isScalarBoundary(_ offset: Int) -> Bool {
        guard offset >= 0, offset <= self.bytes.count else {
            return false
        }
        return offset == self.bytes.count || TextMetrics.isContinuation(self.bytes[offset]) == false
    }

    func line(_ index: Int) -> TextLine {
        let start = self.lineStarts[index]
        guard index + 1 < self.lineStarts.count else {
            return TextLine(index: index, range: start ..< self.bytes.count, fullRange: start ..< self.bytes.count)
        }
        let end = self.lineStarts[index + 1]
        let crlf = end - start >= 2 && self.bytes[end - 2] == TextMetrics.carriageReturn && self.bytes[end - 1] == TextMetrics.lineFeed
        return TextLine(index: index, range: start ..< (end - (crlf == true ? 2 : 1)), fullRange: start ..< end)
    }

    func lineIndex(at offset: Int) -> Int {
        return self.lineStarts.lastIndex { $0 <= offset } ?? 0
    }

    /// The UTF-16 position of `offset`, a scalar boundary outside any CRLF.
    func utf16Position(at offset: Int) -> TextPosition {
        let line = self.lineIndex(at: offset)
        let prefix = String(decoding: self.bytes[self.lineStarts[line] ..< offset], as: UTF8.self)
        return TextPosition(line: line, character: prefix.utf16.count)
    }

    func isInsideCRLF(_ offset: Int) -> Bool {
        guard offset > 0, offset < self.bytes.count else {
            return false
        }
        return self.bytes[offset - 1] == TextMetrics.carriageReturn && self.bytes[offset] == TextMetrics.lineFeed
    }
}
