/// Operations on the persistent AVL tree of `TextNode`s, where `nil` is the empty tree.
///
/// Balancing follows join-based AVL trees (Blelloch, Ferizovic, and Sun, "Just Join for
/// Parallel Ordered Sets", 2016): `join` is the only function that rebalances, and `split`
/// and `concat` are built on it. Positions are UTF-8 offsets relative to the tree's start.
enum TextTree {

    static func height(_ node: TextNode?) -> Int {
        return node?.height ?? 0
    }

    static func metrics(_ node: TextNode?) -> TextMetrics {
        return node?.metrics ?? .zero
    }

    // MARK: - Building

    /// A perfectly balanced tree of `chunks`, in order.
    static func build(_ chunks: ArraySlice<TextChunk>) -> TextNode? {
        guard chunks.isEmpty == false else {
            return nil
        }
        let middle = chunks.startIndex + chunks.count / 2
        return TextNode(Self.build(chunks[..<middle]), chunks[middle], Self.build(chunks[(middle + 1)...]))
    }

    /// The text of `left`, then `chunk`, then `right`, rebalanced. The two trees may differ in
    /// height by any amount.
    static func join(_ left: TextNode?, _ chunk: TextChunk, _ right: TextNode?) -> TextNode {
        if let left, left.height > Self.height(right) + 1 {
            return Self.joinRight(left, chunk, right)
        }
        if let right, right.height > Self.height(left) + 1 {
            return Self.joinLeft(left, chunk, right)
        }
        return TextNode(left, chunk, right)
    }

    /// `join` for a `left` more than one level taller: descends its right spine.
    private static func joinRight(_ left: TextNode, _ chunk: TextChunk, _ right: TextNode?) -> TextNode {
        if let inner = left.right, inner.height > Self.height(right) + 1 {
            let joined = Self.joinRight(inner, chunk, right)
            if joined.height > Self.height(left.left) + 1 {
                return Self.rotateLeft(left.left, left.chunk, joined)
            }
            return TextNode(left.left, left.chunk, joined)
        }
        // Here the inner subtree fits beside `right`; a taller inner subtree needs a double rotation.
        if let inner = left.right, inner.height > Self.height(left.left) {
            return Self.rotateLeft(left.left, left.chunk, Self.rotateRight(inner, chunk, right))
        }
        return TextNode(left.left, left.chunk, TextNode(left.right, chunk, right))
    }

    /// `join` for a `right` more than one level taller: descends its left spine.
    private static func joinLeft(_ left: TextNode?, _ chunk: TextChunk, _ right: TextNode) -> TextNode {
        if let inner = right.left, inner.height > Self.height(left) + 1 {
            let joined = Self.joinLeft(left, chunk, inner)
            if joined.height > Self.height(right.right) + 1 {
                return Self.rotateRight(joined, right.chunk, right.right)
            }
            return TextNode(joined, right.chunk, right.right)
        }
        if let inner = right.left, inner.height > Self.height(right.right) {
            return Self.rotateRight(Self.rotateLeft(left, chunk, inner), right.chunk, right.right)
        }
        return TextNode(TextNode(left, chunk, right.left), right.chunk, right.right)
    }

    /// The node `(left, chunk, pivot)` rotated so `pivot` becomes the root.
    private static func rotateLeft(_ left: TextNode?, _ chunk: TextChunk, _ pivot: TextNode) -> TextNode {
        return TextNode(TextNode(left, chunk, pivot.left), pivot.chunk, pivot.right)
    }

    /// The node `(pivot, chunk, right)` rotated so `pivot` becomes the root.
    private static func rotateRight(_ pivot: TextNode, _ chunk: TextChunk, _ right: TextNode?) -> TextNode {
        return TextNode(pivot.left, pivot.chunk, TextNode(pivot.right, chunk, right))
    }

    // MARK: - Splitting and joining

    /// The first `offset` bytes and the rest. `offset` is a scalar boundary.
    static func split(_ node: TextNode?, at offset: Int) -> (TextNode?, TextNode?) {
        guard let node else {
            return (nil, nil)
        }
        let chunkStart = Self.metrics(node.left).utf8
        if offset <= chunkStart {
            let (before, after) = Self.split(node.left, at: offset)
            return (before, Self.join(after, node.chunk, node.right))
        }
        let chunkEnd = chunkStart + node.chunk.count
        if offset >= chunkEnd {
            let (before, after) = Self.split(node.right, at: offset - chunkEnd)
            return (Self.join(node.left, node.chunk, before), after)
        }
        let (head, tail) = node.chunk.split(at: offset - chunkStart)
        return (Self.join(node.left, head, nil), Self.join(nil, tail, node.right))
    }

    /// The tree without its first chunk, and that chunk; `nil` for an empty tree.
    static func removeFirst(_ node: TextNode?) -> (TextChunk?, TextNode?) {
        guard let node else {
            return (nil, nil)
        }
        guard node.left != nil else {
            return (node.chunk, node.right)
        }
        let (first, rest) = Self.removeFirst(node.left)
        return (first, Self.join(rest, node.chunk, node.right))
    }

    /// The tree without its last chunk, and that chunk; `nil` for an empty tree.
    static func removeLast(_ node: TextNode?) -> (TextNode?, TextChunk?) {
        guard let node else {
            return (nil, nil)
        }
        guard node.right != nil else {
            return (node.left, node.chunk)
        }
        let (rest, last) = Self.removeLast(node.right)
        return (Self.join(node.left, node.chunk, rest), last)
    }

    /// The text of `left` followed by the text of `right`.
    static func concat(_ left: TextNode?, _ right: TextNode?) -> TextNode? {
        let (rest, last) = Self.removeLast(left)
        guard let last else {
            return right
        }
        return Self.join(rest, last, right)
    }

    // MARK: - Reading

    /// The byte at `offset`, or `nil` outside the text.
    static func byte(_ node: TextNode?, at offset: Int) -> UInt8? {
        guard let node else {
            return nil
        }
        let chunkStart = Self.metrics(node.left).utf8
        if offset < chunkStart {
            return Self.byte(node.left, at: offset)
        }
        let inChunk = offset - chunkStart
        if inChunk < node.chunk.count {
            return node.chunk[inChunk]
        }
        return Self.byte(node.right, at: inChunk - node.chunk.count)
    }

    /// Appends the pieces of the chunks between `lower` and `upper`, in order and without
    /// copying their bytes.
    static func appendSlices(_ node: TextNode?, from lower: Int, to upper: Int, into slices: inout [ArraySlice<UInt8>]) -> Void {
        guard let node, lower < upper else {
            return
        }
        let chunkStart = Self.metrics(node.left).utf8
        let chunkEnd = chunkStart + node.chunk.count
        Self.appendSlices(node.left, from: lower, to: min(upper, chunkStart), into: &slices)
        let start = max(lower, chunkStart)
        let end = min(upper, chunkEnd)
        if start < end {
            slices.append(node.chunk.bytes(in: (start - chunkStart) ..< (end - chunkStart)))
        }
        Self.appendSlices(node.right, from: max(lower, chunkEnd) - chunkEnd, to: upper - chunkEnd, into: &slices)
    }

    /// Appends the bytes in `lower ..< upper` to `bytes`. Offsets outside the text are ignored.
    static func append(_ node: TextNode?, from lower: Int, to upper: Int, into bytes: inout [UInt8]) -> Void {
        guard let node, lower < upper else {
            return
        }
        let chunkStart = Self.metrics(node.left).utf8
        let chunkEnd = chunkStart + node.chunk.count
        Self.append(node.left, from: lower, to: min(upper, chunkStart), into: &bytes)
        let start = max(lower, chunkStart)
        let end = min(upper, chunkEnd)
        if start < end {
            bytes += node.chunk.bytes(in: (start - chunkStart) ..< (end - chunkStart))
        }
        Self.append(node.right, from: max(lower, chunkEnd) - chunkEnd, to: upper - chunkEnd, into: &bytes)
    }

    /// The measures of the shortest prefix whose `measure` reaches `value`, extended to the
    /// end of the scalar it ends in.
    ///
    /// For `value <= 0` that's the empty prefix; for a `value` beyond the whole text, the
    /// whole text.
    static func seek(_ node: TextNode?, _ value: Int, before: TextMetrics = .zero, by measure: (TextMetrics) -> Int) -> TextMetrics {
        guard let node else {
            return before
        }
        let chunkStart = before + Self.metrics(node.left)
        if measure(chunkStart) >= value {
            return Self.seek(node.left, value, before: before, by: measure)
        }
        let chunkEnd = chunkStart + node.chunk.metrics
        if measure(chunkEnd) >= value {
            return node.chunk.seek(value, from: chunkStart, by: measure)
        }
        return Self.seek(node.right, value, before: chunkEnd, by: measure)
    }
}
