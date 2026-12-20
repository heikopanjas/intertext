@testable import IntertextText

/// Checks the invariants of a snapshot's tree: AVL balance, cached heights and measures, and
/// chunks that are non-empty and start on a scalar boundary.
enum TreeValidation {

    static func isValid(_ snapshot: TextSnapshot) -> Bool {
        return Self.check(snapshot.root) != nil
    }

    /// The subtree's height and measures, or `nil` when an invariant fails.
    private static func check(_ node: TextNode?) -> (height: Int, metrics: TextMetrics)? {
        guard let node else {
            return (0, .zero)
        }
        guard let left = Self.check(node.left), let right = Self.check(node.right) else {
            return nil
        }
        let chunk = node.chunk
        let height = max(left.height, right.height) + 1
        let metrics = left.metrics + TextMetrics(chunk.bytes) + right.metrics
        guard
            abs(left.height - right.height) <= 1, node.height == height, node.metrics == metrics, chunk.metrics == TextMetrics(chunk.bytes),
            chunk.count > 0, TextMetrics.isContinuation(chunk[0]) == false
        else {
            return nil
        }
        return (height, metrics)
    }
}
