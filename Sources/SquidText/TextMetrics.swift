/// Measures of a run of UTF-8 bytes that combine in O(1), so a tree node can cache them for
/// its whole subtree.
///
/// `lineBreaks` counts CR, LF, and CRLF once each. A CRLF can straddle two runs: `+` sees the
/// left run ending in CR and the right one starting with LF, and counts the pair once.
/// `utf16` counts a scalar at its lead byte, so a prefix that ends inside a scalar already
/// includes it; callers measure prefixes at scalar boundaries only.
struct TextMetrics: Sendable, Equatable {
    static let zero = TextMetrics(utf8: 0, utf16: 0, lineBreaks: 0, startsWithLF: false, endsWithCR: false)
    static let carriageReturn: UInt8 = 0x0D
    static let lineFeed: UInt8 = 0x0A

    private(set) var utf8: Int
    private(set) var utf16: Int
    private(set) var lineBreaks: Int
    private(set) var startsWithLF: Bool
    private(set) var endsWithCR: Bool

    private init(utf8: Int, utf16: Int, lineBreaks: Int, startsWithLF: Bool, endsWithCR: Bool) {
        self.utf8 = utf8
        self.utf16 = utf16
        self.lineBreaks = lineBreaks
        self.startsWithLF = startsWithLF
        self.endsWithCR = endsWithCR
    }

    init(_ bytes: ArraySlice<UInt8>) {
        self = .zero
        for byte in bytes {
            self.append(byte)
        }
    }

    /// `true` for the second to fourth bytes of a multi-byte scalar.
    static func isContinuation(_ byte: UInt8) -> Bool {
        return (byte & 0xC0) == 0x80
    }

    /// Extends the run by one byte.
    mutating func append(_ byte: UInt8) -> Void {
        if self.utf8 == 0 {
            self.startsWithLF = byte == Self.lineFeed
        }
        if byte == Self.carriageReturn {
            self.lineBreaks += 1
        }
        else if byte == Self.lineFeed, self.endsWithCR == false {
            self.lineBreaks += 1
        }
        if Self.isContinuation(byte) == false {
            self.utf16 += 1
        }
        // A four-byte scalar needs a surrogate pair.
        if byte >= 0xF0 {
            self.utf16 += 1
        }
        self.endsWithCR = byte == Self.carriageReturn
        self.utf8 += 1
    }

    /// The measures of `lhs` followed by `rhs`.
    static func + (lhs: TextMetrics, rhs: TextMetrics) -> TextMetrics {
        guard lhs.utf8 > 0 else {
            return rhs
        }
        guard rhs.utf8 > 0 else {
            return lhs
        }
        var lineBreaks = lhs.lineBreaks + rhs.lineBreaks
        if lhs.endsWithCR == true, rhs.startsWithLF == true {
            lineBreaks -= 1
        }
        return TextMetrics(
            utf8: lhs.utf8 + rhs.utf8,
            utf16: lhs.utf16 + rhs.utf16,
            lineBreaks: lineBreaks,
            startsWithLF: lhs.startsWithLF,
            endsWithCR: rhs.endsWithCR
        )
    }
}
