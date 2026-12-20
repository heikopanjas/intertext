import IntertextCore
import IntertextMarkdown
import IntertextOrg

/// Normalization in segments, so that incremental analysis can normalize again only the
/// segments an edit touches.
extension Normalizer {
    /// The segments of Markdown `source`, which starts at `location`. With `resuming`,
    /// `source` continues a document after its start.
    package func segments(markdown source: String, startingAt location: SourceLocation = .start, resuming: Bool = false) -> [NormalizedSegment] {
        let groups = MarkdownParser().groups(source, startingAt: location, resuming: resuming)
        let format = NodeFormat(fullSpan: \MarkdownNode.fullSpan, carriesState: Self.carriesState(markdown:), isBlank: Self.isBlank(markdown:), isHeader: Self.isHeader(markdown:))
        return Self.runs(of: groups, startingAt: location, format: format).map { run in
            return run.segment(self.normalize(markdown: MarkdownSyntaxTree(source: "", nodes: run.nodes)), format: format)
        }
    }

    /// The segments of org `source`, which starts at `location`. With `resuming`, `source`
    /// continues a document after its first non-blank line.
    package func segments(org source: String, startingAt location: SourceLocation = .start, resuming: Bool = false) -> [NormalizedSegment] {
        let groups = OrgParser().groups(source, startingAt: location, resuming: resuming)
        let format = NodeFormat(fullSpan: \OrgNode.fullSpan, carriesState: Self.carriesState(org:), isBlank: Self.isBlank(org:), isHeader: Self.isHeader(org:))
        return Self.runs(of: groups, startingAt: location, format: format).map { run in
            return run.segment(self.normalize(org: OrgSyntaxTree(source: "", nodes: run.nodes)), format: format)
        }
    }

    /// Groups merged into runs: a group joins the previous run while that one still carries
    /// state, or when it is only blank lines.
    private static func runs<Node>(of groups: [NodeGroup<Node>], startingAt start: SourceLocation, format: NodeFormat<Node>) -> [NodeRun<Node>] {
        var runs: [NodeRun<Node>] = []
        var end = start
        for group in groups {
            // A parser never makes an empty group.
            let groupEnd = format.fullSpan(group.nodes[group.nodes.count - 1]).end
            if let last = runs.last, format.carriesState(last.nodes) == true || group.nodes.allSatisfy(format.isBlank) == true {
                runs[runs.count - 1].nodes += group.nodes
                runs[runs.count - 1].dependencyEnd = Self.later(last.dependencyEnd, group.dependencyEnd)
                runs[runs.count - 1].end = groupEnd
            }
            else {
                runs.append(NodeRun(start: end, end: groupEnd, nodes: group.nodes, dependencyEnd: group.dependencyEnd))
            }
            end = groupEnd
        }
        return runs
    }

    /// The later of two dependency ends, where `nil` means the end of the input.
    static func later(_ first: SourceLocation?, _ second: SourceLocation?) -> SourceLocation? {
        guard let first, let second else {
            return nil
        }
        if second.utf8Offset > first.utf8Offset {
            return second
        }
        return first
    }

    /// Whether an ID line at the end of `nodes` still waits for the block below it.
    private static func carriesState(markdown nodes: [MarkdownNode]) -> Bool {
        if case .idLine? = nodes.last {
            return true
        }
        return false
    }

    /// Whether an attached keyword in `nodes` still waits for the block below it: nodes that
    /// produce no block, such as blank lines and other keywords, leave it waiting, as in
    /// `normalize(org:)`.
    private static func carriesState(org nodes: [OrgNode]) -> Bool {
        var pending = false
        for node in nodes {
            if Self.attachedKeyword(node) != nil {
                pending = true
            }
            else if Self.producesBlock(org: node) == true {
                pending = false
            }
        }
        return pending
    }

    private static func producesBlock(org node: OrgNode) -> Bool {
        switch node {
            case .blank:
                return false
            case .keyword:
                return false
            case .propertyDrawer:
                return false
            default:
                return true
        }
    }

    private static func isBlank(markdown node: MarkdownNode) -> Bool {
        if case .blank = node {
            return true
        }
        return false
    }

    private static func isBlank(org node: OrgNode) -> Bool {
        if case .blank = node {
            return true
        }
        return false
    }

    private static func isHeader(markdown node: MarkdownNode) -> Bool {
        if case .frontMatter = node {
            return true
        }
        return false
    }

    /// A file-level drawer or a keyword that sets metadata.
    private static func isHeader(org node: OrgNode) -> Bool {
        switch node {
            case .propertyDrawer:
                return true
            case .keyword(let keyword):
                return OrgKeyword.isAffiliated(key: keyword.key) == false
            default:
                return false
        }
    }
}

/// How the segmenter reads one format's nodes.
private struct NodeFormat<Node> {
    let fullSpan: (Node) -> SourceSpan
    let carriesState: ([Node]) -> Bool
    let isBlank: (Node) -> Bool
    let isHeader: (Node) -> Bool
}

/// Nodes on their way to becoming one segment.
private struct NodeRun<Node> {
    var start: SourceLocation
    var end: SourceLocation
    var nodes: [Node]
    var dependencyEnd: SourceLocation?

    func segment(_ result: NormalizationResult, format: NodeFormat<Node>) -> NormalizedSegment {
        return NormalizedSegment(
            start: self.start, end: self.end, dependencyEnd: self.dependencyEnd, carriesState: format.carriesState(self.nodes),
            hasContent: self.nodes.contains { format.isBlank($0) == false }, isHeader: self.nodes.contains(where: format.isHeader), result: result)
    }
}
