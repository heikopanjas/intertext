import IntertextCore

/// An immutable snapshot of source text, stored as a balanced tree of chunks.
///
/// A snapshot is a value: an edit returns a new snapshot and leaves this one unchanged. The
/// two share every chunk and node the edit didn't touch, so taking a snapshot is O(1) and an
/// edit costs O(log n) plus the size of the chunks it rewrites, never a copy of the whole
/// text. Every node caches the UTF-8, UTF-16, and line-break counts of its subtree, so offset,
/// line, and position lookups descend the tree instead of scanning the text.
///
/// Offsets are UTF-8 byte offsets, the authoritative source coordinates. Edits must fall on
/// Unicode scalar boundaries; reads and conversions check their input and return `nil` for
/// offsets the text can't honor, never a rounded result.
public struct TextSnapshot: Sendable {
    /// The usual chunk size in bytes. Small enough that rewriting a chunk is cheap, large
    /// enough to keep the tree shallow: a 10 MiB text has about 5,000 chunks.
    static let defaultChunkLimit = 2048

    let root: TextNode?
    let chunkLimit: Int

    private init(root: TextNode?, chunkLimit: Int) {
        self.root = root
        self.chunkLimit = chunkLimit
    }

    public init(_ text: String = "") {
        self.init(text, chunkLimit: Self.defaultChunkLimit)
    }

    /// A snapshot with chunks of about `chunkLimit` bytes; tests use small chunks to build
    /// deep trees from short texts.
    init(_ text: String, chunkLimit: Int) {
        let chunks = TextChunk.chunks(of: Array(text.utf8), limit: chunkLimit)
        self.init(root: TextTree.build(ArraySlice(chunks)), chunkLimit: chunkLimit)
    }

    /// The text's length in UTF-8 bytes.
    public var utf8Count: Int {
        return TextTree.metrics(self.root).utf8
    }

    /// The text's length in UTF-16 code units.
    public var utf16Count: Int {
        return TextTree.metrics(self.root).utf16
    }

    /// The whole text.
    public var string: String {
        return self.string(in: 0 ..< self.utf8Count)
    }

    /// Whether the text has the same bytes as `other`. `==` on strings isn't enough for a
    /// source: it also holds for two spellings of a character, such as `é` as one scalar or as
    /// two, which are other bytes in a file and other offsets in the text.
    package func isIdentical(to other: String) -> Bool {
        return self.utf8Count == other.utf8.count && self.bytes(in: 0 ..< self.utf8Count).elementsEqual(other.utf8)
    }

    /// The text in `range`, or `nil` when the range lies outside the text or splits a scalar.
    public func text(in range: Range<Int>) -> String? {
        guard self.isValid(range) == true else {
            return nil
        }
        return self.string(in: range)
    }

    /// A snapshot with `range` replaced by `replacement`, or `nil` when the range lies outside
    /// the text or splits a scalar. An empty range inserts.
    ///
    /// The chunks on either side of the range are rewritten together with the replacement, so
    /// repeated small edits in one place don't leave a trail of tiny chunks.
    public func replacing(_ range: Range<Int>, with replacement: String) -> TextSnapshot? {
        guard self.isValid(range) == true else {
            return nil
        }
        return self.uncheckedReplacing(range, with: replacement)
    }

    /// A snapshot with `edit` applied, or `nil` when its range doesn't name valid locations in
    /// this text (see `range(of:)`).
    public func applying(_ edit: SourceEdit) -> TextSnapshot? {
        guard let range = self.range(of: edit.range) else {
            return nil
        }
        return self.replacing(range, with: edit.replacement)
    }

    // MARK: - Internal

    /// `replacing(_:with:)` for a range already known to be valid.
    func uncheckedReplacing(_ range: Range<Int>, with replacement: String) -> TextSnapshot {
        let (before, rest) = TextTree.split(self.root, at: range.lowerBound)
        let after = TextTree.split(rest, at: range.count).1
        let (head, leading) = TextTree.removeLast(before)
        let (trailing, tail) = TextTree.removeFirst(after)
        var bytes: [UInt8] = []
        if let leading {
            bytes += leading.bytes
        }
        bytes += replacement.utf8
        if let trailing {
            bytes += trailing.bytes
        }
        let middle = TextTree.build(ArraySlice(TextChunk.chunks(of: bytes, limit: self.chunkLimit)))
        return TextSnapshot(root: TextTree.concat(TextTree.concat(head, middle), tail), chunkLimit: self.chunkLimit)
    }

    /// The byte at `offset`, or `nil` outside the text.
    func byte(at offset: Int) -> UInt8? {
        return TextTree.byte(self.root, at: offset)
    }

    /// The text in `range`, which must fall on scalar boundaries inside the text.
    package func string(in range: Range<Int>) -> String {
        return String(decoding: self.bytes(in: range), as: UTF8.self)
    }

    /// The bytes in `range`, which must lie inside the text.
    private func bytes(in range: Range<Int>) -> [UInt8] {
        var bytes: [UInt8] = []
        bytes.reserveCapacity(range.count)
        TextTree.append(self.root, from: range.lowerBound, to: range.upperBound, into: &bytes)
        return bytes
    }

    /// The measures of the text before `offset`, a scalar boundary inside the text.
    func prefix(_ offset: Int) -> TextMetrics {
        return TextTree.seek(self.root, offset) { $0.utf8 }
    }

    /// `true` when `offset` lies in `0 ... utf8Count` and doesn't split a scalar.
    func isScalarBoundary(_ offset: Int) -> Bool {
        guard offset >= 0, offset <= self.utf8Count else {
            return false
        }
        if let byte = self.byte(at: offset) {
            return TextMetrics.isContinuation(byte) == false
        }
        return true
    }

    /// `true` when `offset` lies between the CR and LF of a CRLF.
    func isInsideCRLF(_ offset: Int) -> Bool {
        return self.byte(at: offset - 1) == TextMetrics.carriageReturn && self.byte(at: offset) == TextMetrics.lineFeed
    }
}
