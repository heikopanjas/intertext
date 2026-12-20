/// How far a stretch of source moved: its UTF-8 offsets by `offset` bytes and its lines by
/// `line` lines.
///
/// Columns don't change, so a shift applies only to positions on lines that start after the
/// edit that moved them, such as the blocks following an edited paragraph.
package struct SourceShift: Sendable, Equatable {
    package var offset: Int
    package var line: Int

    package init(offset: Int, line: Int) {
        self.offset = offset
        self.line = line
    }

    /// The shift that moves positions relative to `from` so they are relative to `to`.
    package init(from: SourceLocation, to: SourceLocation) {
        self.init(offset: to.utf8Offset - from.utf8Offset, line: to.line - from.line)
    }

    /// `true` when nothing moves.
    package var isZero: Bool {
        return self.offset == 0 && self.line == 0
    }

    package func apply(to location: SourceLocation) -> SourceLocation {
        return SourceLocation(utf8Offset: location.utf8Offset + self.offset, line: location.line + self.line, column: location.column)
    }

    package func apply(to span: SourceSpan?) -> SourceSpan? {
        return span.map { SourceSpan(start: self.apply(to: $0.start), end: self.apply(to: $0.end)) }
    }
}
