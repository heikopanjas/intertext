/// The top-level nodes a parser produced in one step, and how far ahead it read for them.
///
/// A parser that starts again at a group's first line, in the same state, produces the same
/// group as long as no line up to `dependencyEnd` changed. Incremental analysis uses this to
/// reparse only the groups an edit can affect.
package struct NodeGroup<Node: Sendable>: Sendable {
    package var nodes: [Node]
    /// The end of the furthest line the parser read, terminator included; `nil` when it read
    /// to the end of its input.
    package var dependencyEnd: SourceLocation?

    package init(nodes: [Node], dependencyEnd: SourceLocation?) {
        self.nodes = nodes
        self.dependencyEnd = dependencyEnd
    }

    /// A group of `nodes` whose lookahead `reader` measured.
    package init(nodes: [Node], reader: LineReader) {
        var dependencyEnd: SourceLocation?
        if reader.furthest < reader.lines.count {
            dependencyEnd = reader.lines[reader.furthest].fullSpan.end
        }
        self.init(nodes: nodes, dependencyEnd: dependencyEnd)
    }
}
