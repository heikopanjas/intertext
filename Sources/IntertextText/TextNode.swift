/// One node of the persistent AVL tree behind `TextSnapshot`: a chunk between the text of its
/// left and right subtrees.
///
/// Nodes never change after construction. An edit builds new nodes along the paths it touches
/// and shares every other node with the snapshot it started from, which is what keeps older
/// snapshots valid and cheap.
final class TextNode: Sendable {
    let left: TextNode?
    let chunk: TextChunk
    let right: TextNode?
    let height: Int
    /// The measures of the whole subtree.
    let metrics: TextMetrics

    init(_ left: TextNode?, _ chunk: TextChunk, _ right: TextNode?) {
        self.left = left
        self.chunk = chunk
        self.right = right
        self.height = max(TextTree.height(left), TextTree.height(right)) + 1
        self.metrics = TextTree.metrics(left) + chunk.metrics + TextTree.metrics(right)
    }
}
