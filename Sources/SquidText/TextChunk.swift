/// A run of whole UTF-8 scalars held by one tree node, with its cached measures.
///
/// `bytes` is a slice: chunks cut from one buffer share it, so building and splitting chunks
/// copies nothing. A chunk never starts or ends inside a scalar, but a CRLF may straddle two
/// chunks.
struct TextChunk: Sendable {
    let bytes: ArraySlice<UInt8>
    let metrics: TextMetrics

    init(_ bytes: ArraySlice<UInt8>) {
        self.bytes = bytes
        self.metrics = TextMetrics(bytes)
    }

    var count: Int {
        return self.bytes.count
    }

    /// The byte at `offset`, counted from the chunk's start.
    subscript(offset: Int) -> UInt8 {
        return self.bytes[self.bytes.startIndex + offset]
    }

    /// The bytes from `range`, counted from the chunk's start.
    func bytes(in range: Range<Int>) -> ArraySlice<UInt8> {
        let start = self.bytes.startIndex
        return self.bytes[(start + range.lowerBound) ..< (start + range.upperBound)]
    }

    /// The chunk cut in two at `offset`, a scalar boundary strictly inside it.
    func split(at offset: Int) -> (TextChunk, TextChunk) {
        return (TextChunk(self.bytes(in: 0 ..< offset)), TextChunk(self.bytes(in: offset ..< self.count)))
    }

    /// Scans forward from the chunk's start until `measure` reaches `value`, then past the
    /// rest of the scalar it reached it in.
    /// - Parameters:
    ///   - value: The measure to reach; more than `measure(start)`.
    ///   - start: The measures of all text before this chunk.
    ///   - measure: The measure to compare, such as `\.lineBreaks`.
    /// - Returns: The measures of all text up to the position found.
    func seek(_ value: Int, from start: TextMetrics, by measure: (TextMetrics) -> Int) -> TextMetrics {
        var metrics = start
        var index = self.bytes.startIndex
        while index < self.bytes.endIndex, measure(metrics) < value || TextMetrics.isContinuation(self.bytes[index]) == true {
            metrics.append(self.bytes[index])
            index += 1
        }
        return metrics
    }

    /// `bytes` cut into chunks of about `limit` bytes that share one buffer.
    /// - Parameters:
    ///   - bytes: Valid UTF-8.
    ///   - limit: The target chunk size; at least 8, so that moving a cut back to a scalar
    ///     boundary never empties a chunk.
    /// - Returns: The chunks in order; none for empty `bytes`.
    static func chunks(of bytes: [UInt8], limit: Int) -> [TextChunk] {
        let count = (bytes.count + limit - 1) / limit
        var chunks: [TextChunk] = []
        chunks.reserveCapacity(count)
        var start = 0
        for index in 0 ..< count {
            var end = bytes.count * (index + 1) / count
            while end < bytes.count, TextMetrics.isContinuation(bytes[end]) == true {
                end -= 1
            }
            chunks.append(TextChunk(bytes[start ..< end]))
            start = end
        }
        return chunks
    }
}
