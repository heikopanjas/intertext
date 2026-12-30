import IntertextCore

/// The top of a source code file as Intertext reads it: an optional shebang, an optional
/// encoding declaration, and the optional `intertext-id:` marker after them.
///
/// The marker must be the first line, or come directly after a shebang (`#!…`) or an
/// encoding declaration, or after both, in that order. An encoding declaration is a comment
/// containing `coding:` or `coding=`, as Python, Ruby, and Emacs write it, an XML
/// declaration, or a CSS `@charset` rule. A marker anywhere else is ordinary text. Only the
/// first three lines are read, so the header costs the same for any file size.
public struct CodeHeader: Sendable, Equatable {
    public let comment: CommentSyntax
    /// The marker, when the header has one.
    public let marker: IDMarker?
    /// Where a new marker line goes: after the shebang and encoding lines.
    public let insertionPoint: SourceLocation
    private let insertionPrefix: String
    private let insertionSuffix: String

    /// Reads the header of `source`, whose comments use `comment`.
    public init(source: String, comment: CommentSyntax) {
        self.comment = comment
        let lines = SourceLine.split(source, limit: 3)
        var position = 0
        if let first = lines.first, first.text.hasPrefix("#!") == true {
            position = 1
        }
        if position < lines.count, Self.isEncodingDeclaration(lines[position].text, comment: comment) == true {
            position += 1
        }
        self.marker = position < lines.count ? Self.marker(in: lines[position], comment: comment) : nil

        // A new marker line reuses the line terminator of the line it follows or precedes.
        guard position > 0 else {
            self.insertionPoint = .start
            self.insertionPrefix = ""
            self.insertionSuffix = lines.first.map { $0.terminator.isEmpty == true ? "\n" : String($0.terminator) } ?? "\n"
            return
        }
        let previous = lines[position - 1]
        if previous.terminator.isEmpty == true {
            self.insertionPoint = previous.span.end
            self.insertionPrefix = "\n"
            self.insertionSuffix = ""
        }
        else {
            self.insertionPoint = previous.fullSpan.end
            self.insertionPrefix = ""
            self.insertionSuffix = String(previous.terminator)
        }
    }

    /// The edit that adds a marker line for `id` to a file of `language`, or `nil` when there is
    /// no safe place: the language has no comments, its files don't start with code, or
    /// `source` starts with a line that has to stay the first one.
    public static func markerInsertion(id: String, into source: String, language: CodeLanguage) -> SourceEdit? {
        let first = SourceLine.split(source, limit: 1).first?.text.filter { $0.isWhitespace == false }.lowercased() ?? ""
        guard let comment = language.comment, language.allowsNewMarkers == true, language.firstLinePrefixes.contains(where: first.hasPrefix) == false else {
            return nil
        }
        return CodeHeader(source: source, comment: comment).markerInsertion(id: id)
    }

    /// The edit that adds a marker line for `id` at ``insertionPoint``. A file that ends
    /// without a line terminator still does after the edit.
    public func markerInsertion(id: String) -> SourceEdit {
        let range = SourceSpan(start: self.insertionPoint, end: self.insertionPoint)
        return SourceEdit(range: range, replacement: self.insertionPrefix + self.comment.marker(id: id) + self.insertionSuffix)
    }

    private static func isEncodingDeclaration(_ line: Substring, comment: CommentSyntax) -> Bool {
        let text = line.drop { $0 == " " || $0 == "\t" }
        if text.hasPrefix("<?xml") == true || text.hasPrefix("@charset") == true {
            return true
        }
        guard text.hasPrefix(comment.prefix) == true else {
            return false
        }
        return text.contains("coding:") == true || text.contains("coding=") == true
    }

    /// The marker on `line`: the comment prefix, `intertext-id:`, the value, and the comment
    /// suffix, with optional spaces and tabs between them.
    private static func marker(in line: SourceLine, comment: CommentSyntax) -> IDMarker? {
        let isSpace: (Character) -> Bool = { $0 == " " || $0 == "\t" }
        var scanner = SourceScanner(line.text, startingAt: line.span.start)
        scanner.advance(while: isSpace)
        guard scanner.match(comment.prefix) == true else {
            return nil
        }
        scanner.advance(while: isSpace)
        guard scanner.match("intertext-id:") == true else {
            return nil
        }
        scanner.advance(while: isSpace)
        var value = line.text[scanner.index...]
        while let last = value.last, isSpace(last) == true {
            value.removeLast()
        }
        if comment.suffix.isEmpty == false {
            guard value.hasSuffix(comment.suffix) == true else {
                return nil
            }
            value.removeLast(comment.suffix.count)
            while let last = value.last, isSpace(last) == true {
                value.removeLast()
            }
        }
        let valueStart = scanner.location
        for _ in 0 ..< value.count {
            scanner.advance()
        }
        return IDMarker(value: String(value), valueSpan: SourceSpan(start: valueStart, end: scanner.location), span: line.span)
    }
}
