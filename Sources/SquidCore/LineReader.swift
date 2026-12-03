/// A cursor over pre-split lines with O(1) lookahead and backtracking.
///
/// The reader remembers the furthest line its `peek` reached, so a parser can tell how far
/// ahead a construct looked: the lines it depends on beyond its own.
package struct LineReader: Sendable {
    package let lines: [SourceLine]
    package private(set) var position: Int
    /// The highest line index `peek` was asked for since the last ``markFurthest()``; at
    /// least `lines.count` when it looked past the last line.
    package private(set) var furthest: Int
    private let start: SourceLocation

    /// Reads `source`, whose first line starts at `location`.
    package init(_ source: String, startingAt location: SourceLocation = .start) {
        self.init(lines: SourceLine.split(source, startingAt: location), startingAt: location)
    }

    package init(lines: [SourceLine], startingAt location: SourceLocation = .start) {
        self.lines = lines
        self.position = 0
        self.furthest = -1
        self.start = location
    }

    /// Starts measuring lookahead again from the current line.
    package mutating func markFurthest() -> Void {
        self.furthest = self.position
    }

    package var isAtEnd: Bool {
        return self.position >= self.lines.count
    }

    package mutating func peek(_ offset: Int = 0) -> SourceLine? {
        let index = self.position + offset
        self.furthest = max(self.furthest, index)
        guard self.lines.indices.contains(index) else {
            return nil
        }
        return self.lines[index]
    }

    @discardableResult
    package mutating func advance() -> SourceLine? {
        guard self.isAtEnd == false else {
            return nil
        }
        defer { self.position += 1 }
        return self.lines[self.position]
    }

    package mutating func seek(to position: Int) -> Void {
        self.position = position
    }

    /// Start of the current line, or `endLocation` when exhausted.
    package var location: SourceLocation {
        guard self.lines.indices.contains(self.position) == true else {
            return self.endLocation
        }
        return self.lines[self.position].fullSpan.start
    }

    /// The end of the last line, or the start location for empty source.
    package var endLocation: SourceLocation {
        return self.lines.last?.fullSpan.end ?? self.start
    }
}
