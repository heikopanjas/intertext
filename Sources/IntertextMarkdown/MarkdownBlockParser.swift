import IntertextCore

/// Splits Markdown source into `MarkdownNode`s, line by line.
///
/// Mirrors `OrgBlockParser`'s dispatch shape: unrecognized constructs (lists,
/// block quotes, thematic breaks, setext underlines, indented code, HTML
/// blocks) route to `.unknown` rather than being absorbed into a paragraph.
/// A continuation line immediately after an `.unknown` line is not merged
/// into it — it is reclassified on its own, most often becoming a paragraph.
struct MarkdownBlockParser {
    func parse(_ source: String) -> [MarkdownNode] {
        return self.groups(source).flatMap(\.nodes)
    }

    /// The top-level nodes of `source`, one group per node, with each node's lookahead.
    /// `source` starts at `location`; with `resuming`, it continues a document after its
    /// start, so no front matter is read.
    func groups(_ source: String, startingAt location: SourceLocation = .start, resuming: Bool = false) -> [NodeGroup<MarkdownNode>] {
        var reader = LineReader(source, startingAt: location)
        var groups: [NodeGroup<MarkdownNode>] = []
        // Looking for front matter that never closes reads to the end; the first node depends
        // on that search too.
        var inheritsLookahead = resuming == false
        if resuming == false, let frontMatter = MarkdownFrontMatterParser.parse(&reader) {
            groups.append(NodeGroup(nodes: [.frontMatter(frontMatter)], reader: reader))
            inheritsLookahead = false
        }

        while let line = reader.peek() {
            if inheritsLookahead == false {
                reader.markFurthest()
            }
            inheritsLookahead = false
            let node = Self.node(at: line, &reader)
            groups.append(NodeGroup(nodes: [node], reader: reader))
        }

        return groups
    }

    /// The top-level node starting at `line`, the reader's current line.
    private static func node(at line: SourceLine, _ reader: inout LineReader) -> MarkdownNode {
        if line.isBlank == true {
            return .blank(Self.consumeBlank(line, &reader))
        }
        if let heading = Self.parseHeading(line) {
            reader.advance()
            return .heading(heading)
        }
        if let opening = Self.fencedCodeBlockOpening(line) {
            return .fencedCodeBlock(Self.parseFencedCodeBlock(line, opening, &reader))
        }
        if let marker = Self.topLevelListMarker(line) {
            return .list(Self.parseList(line, marker, &reader))
        }
        if let idLine = Self.idLine(line) {
            reader.advance()
            return .idLine(idLine)
        }
        if Self.isOutOfScopeBlockStarter(line) == true {
            reader.advance()
            return .unknown(MarkdownUnknownLines(text: String(line.text), span: line.span, fullSpan: line.fullSpan))
        }
        return .paragraph(Self.consumeParagraph(line, &reader))
    }

    // MARK: - Blank lines

    /// `firstLine` is the caller's already-peeked, already-confirmed-blank line;
    /// this function advances the reader past it and any further blank lines.
    private static func consumeBlank(_ firstLine: SourceLine, _ reader: inout LineReader) -> MarkdownBlankLines {
        reader.advance()
        var lastLine = firstLine
        var count = 1
        while let line = reader.peek(), line.isBlank == true {
            lastLine = line
            count += 1
            reader.advance()
        }
        return MarkdownBlankLines(lineCount: count, span: SourceSpan(start: firstLine.fullSpan.start, end: lastLine.fullSpan.end))
    }

    // MARK: - Paragraphs

    /// `firstLine` is the caller's already-peeked, already-confirmed-paragraph-starting
    /// line; this function advances the reader past it and any further paragraph lines.
    private static func consumeParagraph(_ firstLine: SourceLine, _ reader: inout LineReader) -> MarkdownParagraph {
        reader.advance()
        var lines: [SourceLine] = [firstLine]
        var lastLine = firstLine
        while let line = reader.peek(),
            line.isBlank == false,
            Self.parseHeading(line) == nil,
            Self.fencedCodeBlockOpening(line) == nil,
            Self.topLevelListMarker(line) == nil,
            Self.isOutOfScopeBlockStarter(line) == false
        {
            lines.append(line)
            lastLine = line
            reader.advance()
        }

        var text = ""
        for (index, line) in lines.enumerated() {
            text += line.text
            if index < lines.count - 1 {
                text += line.terminator
            }
        }

        let span = SourceSpan(start: firstLine.span.start, end: lastLine.span.end)
        let fullSpan = SourceSpan(start: firstLine.fullSpan.start, end: lastLine.fullSpan.end)
        // `text` is never empty here: a line with empty text is whitespace-only,
        // so it is classified `.isBlank` before ever reaching this function.
        let inlines = MarkdownInlineParser.parse(Substring(text), startingAt: span.start)
        return MarkdownParagraph(inlines: inlines, span: span, fullSpan: fullSpan)
    }

    // MARK: - ATX headings

    static func parseHeading(_ line: SourceLine) -> MarkdownHeading? {
        guard line.leadingSpaceCount <= 3 else {
            return nil
        }

        // The heading is parsed without its trailing ID comment, so the comment never becomes
        // title text or affects the closing `#` run.
        let idComment = Self.trailingIDComment(line)
        let content = line.text[..<(idComment?.contentEnd ?? line.text.endIndex)]
        var scanner = SourceScanner(content, startingAt: line.span.start)
        scanner.advance(while: { $0 == " " })
        let markerStart = scanner.location
        let hashes = scanner.advance(while: { $0 == "#" })
        guard (1 ... 6).contains(hashes.count) == true else {
            return nil
        }
        let markerSpan = scanner.span(from: markerStart)

        if scanner.isAtEnd == false {
            guard scanner.current == " " else {
                return nil
            }
            scanner.advance()
        }

        let restStart = scanner.location
        let restStartIndex = scanner.index

        var words: [(text: Substring, endIndex: Substring.Index, start: SourceLocation, end: SourceLocation)] = []
        while scanner.isAtEnd == false {
            scanner.advance(while: { $0 == " " })
            guard scanner.isAtEnd == false else {
                break
            }
            let wordStart = scanner.location
            let wordText = scanner.advance(while: { $0 != " " })
            words.append((wordText, scanner.index, wordStart, scanner.location))
        }
        let restSpan = SourceSpan(start: restStart, end: scanner.location)

        var closingSequenceSpan: SourceSpan?
        let titleText: Substring
        let titleSpan: SourceSpan

        if let lastWord = words.last, lastWord.text.isEmpty == false, lastWord.text.allSatisfy({ $0 == "#" }) == true {
            closingSequenceSpan = SourceSpan(start: lastWord.start, end: lastWord.end)
            if words.count == 1 {
                titleText = line.text[restStartIndex ..< restStartIndex]
                titleSpan = SourceSpan(start: restStart, end: restStart)
            }
            else {
                let priorWord = words[words.count - 2]
                titleText = line.text[restStartIndex ..< priorWord.endIndex]
                titleSpan = SourceSpan(start: restStart, end: priorWord.end)
            }
        }
        else {
            titleText = line.text[restStartIndex ..< scanner.index]
            titleSpan = restSpan
        }

        let title: [MarkdownInline] = titleText.isEmpty == true ? [] : MarkdownInlineParser.parse(titleText, startingAt: titleSpan.start)

        return MarkdownHeading(
            level: hashes.count,
            markerSpan: markerSpan,
            title: title,
            titleSpan: titleSpan,
            closingSequenceSpan: closingSequenceSpan,
            idComment: idComment?.comment,
            indentation: line.leadingSpaceCount,
            span: line.span,
            fullSpan: line.fullSpan
        )
    }

    /// A `<!-- id: value -->` comment ending `line`, preceded by a space, and the index where
    /// the heading content before it ends.
    private static func trailingIDComment(_ line: SourceLine) -> (comment: MarkdownIDComment, contentEnd: Substring.Index)? {
        let text = line.text
        var searchEnd = text.endIndex
        var commentStart: Substring.Index?
        while let index = text[..<searchEnd].lastIndex(of: "<") {
            if text[index...].hasPrefix("<!--") == true {
                commentStart = index
                break
            }
            searchEnd = index
        }
        guard let commentStart, commentStart > text.startIndex, text[text.index(before: commentStart)] == " " else {
            return nil
        }

        var scanner = SourceScanner(text, startingAt: line.span.start)
        while scanner.index < commentStart {
            scanner.advance()
        }
        guard let comment = MarkdownCommentScanner.idComment(&scanner) else {
            return nil
        }
        scanner.advance(while: { $0 == " " })
        guard scanner.isAtEnd == true else {
            return nil
        }

        var contentEnd = commentStart
        while contentEnd > text.startIndex, text[text.index(before: contentEnd)] == " " {
            contentEnd = text.index(before: contentEnd)
        }
        return (comment, contentEnd)
    }

    /// A line holding only an ID comment, with up to 3 leading spaces.
    private static func idLine(_ line: SourceLine) -> MarkdownIDLine? {
        guard line.leadingSpaceCount <= 3 else {
            return nil
        }
        var scanner = SourceScanner(line.text, startingAt: line.span.start)
        scanner.advance(while: { $0 == " " })
        guard let comment = MarkdownCommentScanner.idComment(&scanner) else {
            return nil
        }
        scanner.advance(while: { $0 == " " })
        guard scanner.isAtEnd == true else {
            return nil
        }
        return MarkdownIDLine(comment: comment, span: line.span, fullSpan: line.fullSpan)
    }

    // MARK: - Fenced code blocks

    static func fencedCodeBlockOpening(_ line: SourceLine) -> (character: Character, length: Int)? {
        guard line.leadingSpaceCount <= 3 else {
            return nil
        }
        var scanner = SourceScanner(line.text, startingAt: line.span.start)
        scanner.advance(while: { $0 == " " })
        guard let character = scanner.current, character == "`" || character == "~" else {
            return nil
        }
        let run = scanner.advance(while: { $0 == character })
        guard run.count >= 3 else {
            return nil
        }

        if character == "`" {
            // A backtick info string may not itself contain a backtick.
            guard line.text[scanner.index...].contains("`") == false else {
                return nil
            }
        }
        return (character, run.count)
    }

    /// `beginLine`/`opening` are the caller's already-peeked line and its
    /// already-computed fence character/length; this function advances the
    /// reader past the opening fence, the body, and the closing fence.
    private static func parseFencedCodeBlock(
        _ beginLine: SourceLine,
        _ opening: (character: Character, length: Int),
        _ reader: inout LineReader
    ) -> MarkdownFencedCodeBlock {
        var scanner = SourceScanner(beginLine.text, startingAt: beginLine.span.start)
        scanner.advance(while: { $0 == " " })
        scanner.advance(while: { $0 == opening.character })

        let infoStartIndex = scanner.index
        let infoStart = scanner.location
        scanner.advanceToEnd()
        let infoString = beginLine.text[infoStartIndex ..< scanner.index]
        let infoStringSpan: SourceSpan? = infoString.isEmpty == true ? nil : SourceSpan(start: infoStart, end: scanner.location)

        let indentation = beginLine.leadingSpaceCount
        // The whole opening line (fence + info string), mirroring OrgSourceBlock.beginSpan.
        let openingFenceSpan = beginLine.span
        let beginFullSpan = beginLine.fullSpan
        reader.advance()

        var bodyLines: [SourceLine] = []
        var closingFenceSpan: SourceSpan?
        var closingFullSpan: SourceSpan?

        while let line = reader.peek() {
            if Self.isClosingFence(line, character: opening.character, minimumLength: opening.length) == true {
                closingFenceSpan = line.span
                closingFullSpan = line.fullSpan
                reader.advance()
                break
            }
            bodyLines.append(line)
            reader.advance()
        }

        var body = ""
        for line in bodyLines {
            body += line.text
            body += line.terminator
        }

        let bodySpan: SourceSpan?
        if let firstBodyLine = bodyLines.first, let lastBodyLine = bodyLines.last {
            bodySpan = SourceSpan(start: firstBodyLine.span.start, end: lastBodyLine.span.end)
        }
        else {
            bodySpan = nil
        }

        let contentEnd = closingFenceSpan?.end ?? bodyLines.last?.span.end ?? openingFenceSpan.end
        let fullEnd = closingFullSpan?.end ?? bodyLines.last?.fullSpan.end ?? beginFullSpan.end

        return MarkdownFencedCodeBlock(
            fenceCharacter: opening.character,
            fenceLength: opening.length,
            indentation: indentation,
            infoString: String(infoString),
            infoStringSpan: infoStringSpan,
            body: body,
            bodySpan: bodySpan,
            openingFenceSpan: openingFenceSpan,
            closingFenceSpan: closingFenceSpan,
            span: SourceSpan(start: openingFenceSpan.start, end: contentEnd),
            fullSpan: SourceSpan(start: beginFullSpan.start, end: fullEnd)
        )
    }

    private static func isClosingFence(_ line: SourceLine, character: Character, minimumLength: Int) -> Bool {
        guard line.leadingSpaceCount <= 3 else {
            return false
        }
        var scanner = SourceScanner(line.text, startingAt: line.span.start)
        scanner.advance(while: { $0 == " " })
        guard scanner.current == character else {
            return false
        }
        let run = scanner.advance(while: { $0 == character })
        guard run.count >= minimumLength else {
            return false
        }
        scanner.advance(while: { $0 == " " })
        return scanner.isAtEnd
    }

    // MARK: - Out-of-scope constructs

    static func isOutOfScopeBlockStarter(_ line: SourceLine) -> Bool {
        if line.leadingSpaceCount >= 4 {
            return true  // indented code block
        }

        let content = line.text.drop(while: { $0 == " " })
        guard let first = content.first else {
            return false
        }

        switch first {
            case ">", "<":
                return true
            case "-", "*", "_", "=":
                // The list-marker-shaped half of "-"/"*" is handled earlier in
                // the dispatch chain by `topLevelListMarker`, which always runs
                // first — by the time this function is reached, a marker
                // immediately followed by a space has already been claimed, so
                // only the thematic-break/setext-underline shape is left to
                // check here.
                return Self.isBreakOrUnderlineLine(content)
            default:
                return false
        }
    }

    /// A thematic break (`---`, `***`, `___`) or a setext heading underline
    /// (`===`, `---`): the trimmed line is one repeated character from `-_*=`.
    private static func isBreakOrUnderlineLine(_ content: Substring) -> Bool {
        let trimmed = content.reversed().drop(while: { $0 == " " })
        guard let first = trimmed.first, "-_*=".contains(first) == true else {
            return false
        }
        return trimmed.allSatisfy { $0 == first }
    }

    // MARK: - Lists

    /// One physical line's list-marker shape, if any: the family (marker
    /// character for unordered, delimiter character *and the item's own
    /// written number* for ordered), the marker's own span, and the column
    /// item content starts at. No indentation cap — used internally by
    /// `parseListItem` for nested markers, which sit well past any
    /// top-level threshold. See `OrgBlockParser.ListMarkerMatch` for why the
    /// ordered number lives on the case itself rather than a separate
    /// `Int?` field.
    private struct ListMarkerMatch {
        enum Family {
            case unordered(Character)
            case ordered(delimiter: Character, number: Int)
        }
        let family: Family
        let markerSpan: SourceSpan
        let contentIndent: Int
    }

    /// Same rule as `OrgBlockParser.sameListFamily`: same character/delimiter
    /// continues the list regardless of an ordered item's own number.
    private static func sameListFamily(_ a: ListMarkerMatch.Family, _ b: ListMarkerMatch.Family) -> Bool {
        switch (a, b) {
            case (.unordered(let ac), .unordered(let bc)):
                return ac == bc
            case (.ordered(let ad, _), .ordered(let bd, _)):
                return ad == bd
            default:
                return false
        }
    }

    /// No indentation cap — for recognizing a marker already known to be
    /// inside a list (nested items, siblings, family-change checks). A
    /// marker with no space immediately following it is never a match,
    /// which is what keeps this from colliding with a thematic break
    /// (`---`, `***`): those have no space after the first character.
    private static func rawListMarker(_ line: SourceLine) -> ListMarkerMatch? {
        var scanner = SourceScanner(line.text, startingAt: line.span.start)
        scanner.advance(while: { $0 == " " })
        let markerStart = scanner.location

        if let character = scanner.current, character == "-" || character == "+" || character == "*" {
            scanner.advance()
            let markerSpan = scanner.span(from: markerStart)
            guard scanner.current == " " else {
                return nil
            }
            scanner.advance(while: { $0 == " " })
            return ListMarkerMatch(family: .unordered(character), markerSpan: markerSpan, contentIndent: scanner.location.column - 1)
        }

        guard let first = scanner.current, first.isNumber == true else {
            return nil
        }
        let digits = scanner.advance(while: { $0.isNumber == true })
        guard let delimiter = scanner.current, delimiter == "." || delimiter == ")" else {
            return nil
        }
        scanner.advance()
        let markerSpan = scanner.span(from: markerStart)
        guard scanner.current == " " else {
            return nil
        }
        scanner.advance(while: { $0 == " " })
        guard let number = Int(digits) else {
            return nil
        }
        return ListMarkerMatch(family: .ordered(delimiter: delimiter, number: number), markerSpan: markerSpan, contentIndent: scanner.location.column - 1)
    }

    /// For deciding whether a *fresh* list starts — mirrors
    /// `fencedCodeBlockOpening`'s own `<= 3` cap, which exists for the same
    /// reason: 4+ leading spaces is Markdown's indented-code-block rule.
    /// Reusing the uncapped `rawListMarker` here would let a fresh
    /// (non-nested) list start under what should be an indented code block.
    private static func topLevelListMarker(_ line: SourceLine) -> ListMarkerMatch? {
        guard line.leadingSpaceCount <= 3 else {
            return nil
        }
        return Self.rawListMarker(line)
    }

    /// A content-bearing fragment feeding an item's paragraph accumulator —
    /// either the marker line's own trailing suffix, or a whole
    /// continuation line, joined the same raw, unstripped way
    /// `consumeParagraph` joins wrapped lines. See `OrgBlockParser`'s
    /// identical fragment type for why stripping indentation before joining
    /// would corrupt inline spans.
    private struct ContentFragment {
        let text: Substring
        let terminator: Substring
        let span: SourceSpan
        let fullSpanEnd: SourceLocation
    }

    private static func joinFragments(_ fragments: [ContentFragment]) -> (text: String, span: SourceSpan, fullSpan: SourceSpan) {
        var text = ""
        for (index, fragment) in fragments.enumerated() {
            text += fragment.text
            if index < fragments.count - 1 {
                text += fragment.terminator
            }
        }
        let first = fragments[0]
        let last = fragments[fragments.count - 1]
        let span = SourceSpan(start: first.span.start, end: last.span.end)
        let fullSpan = SourceSpan(start: first.span.start, end: last.fullSpanEnd)
        return (text, span, fullSpan)
    }

    /// `firstLine`/`firstMarker` are the caller's already-peeked,
    /// already-confirmed-list-starting line and its marker; this function
    /// advances the reader past every item in the list.
    private static func parseList(_ firstLine: SourceLine, _ firstMarker: ListMarkerMatch, _ reader: inout LineReader) -> MarkdownList {
        let listIndent = firstLine.leadingSpaceCount
        var items: [MarkdownListItem] = []
        var currentLine = firstLine
        var currentMarker = firstMarker

        while true {
            items.append(Self.parseListItem(currentLine, currentMarker, &reader))
            guard let nextLine = reader.peek(),
                nextLine.leadingSpaceCount == listIndent,
                let nextMarker = Self.rawListMarker(nextLine),
                Self.sameListFamily(nextMarker.family, firstMarker.family) == true
            else {
                break
            }
            currentLine = nextLine
            currentMarker = nextMarker
        }

        let lastConsumedLine = reader.lines[reader.position - 1]
        let kind: MarkdownListKind
        switch firstMarker.family {
            case .unordered(let marker):
                kind = .unordered(marker: marker)
            case .ordered(let delimiter, let number):
                kind = .ordered(delimiter: delimiter, start: number)
        }
        return MarkdownList(
            kind: kind,
            items: items,
            span: SourceSpan(start: firstLine.span.start, end: lastConsumedLine.span.end),
            fullSpan: SourceSpan(start: firstLine.fullSpan.start, end: lastConsumedLine.fullSpan.end)
        )
    }

    /// `markerLine`/`marker` are the caller's already-peeked,
    /// already-confirmed-item-starting line and its marker; this function
    /// advances the reader past everything belonging to this one item —
    /// wrapped paragraph text and any nested sublists — stopping at
    /// (without consuming) whatever line ends it. Never calls
    /// `isOutOfScopeBlockStarter` — that function's indentation shortcuts
    /// are calibrated for top-level dispatch, not for classifying a line
    /// already known to be inside a list item.
    /// The GitHub task list checkbox `text` starts with: `[ ]`, `[x]`, or `[X]`, followed by a
    /// space or the end of the line.
    private static func taskCheckbox(at text: Substring) -> CheckboxState? {
        let characters = Array(text.prefix(4))
        guard characters.count >= 3, characters[0] == "[", characters[2] == "]", characters.count == 3 || characters[3] == " " else {
            return nil
        }
        switch characters[1] {
            case " ":
                return .unchecked
            case "x", "X":
                return .checked
            default:
                return nil
        }
    }

    private static func parseListItem(_ markerLine: SourceLine, _ marker: ListMarkerMatch, _ reader: inout LineReader) -> MarkdownListItem {
        let itemIndent = markerLine.leadingSpaceCount
        let contentIndent = marker.contentIndent
        reader.advance()

        var blocks: [MarkdownNode] = []
        var contentScanner = SourceScanner(markerLine.text, startingAt: markerLine.span.start)
        for _ in 0 ..< contentIndent {
            contentScanner.advance()
        }
        var checkbox: CheckboxState?
        var checkboxSpan: SourceSpan?
        if let state = Self.taskCheckbox(at: markerLine.text[contentScanner.index...]) {
            let checkboxStart = contentScanner.location
            for _ in 0 ..< 3 {
                contentScanner.advance()
            }
            checkbox = state
            checkboxSpan = contentScanner.span(from: checkboxStart)
            contentScanner.advance(while: { $0 == " " })
        }
        var fragments: [ContentFragment] = [
            ContentFragment(
                text: markerLine.text[contentScanner.index...],
                terminator: markerLine.terminator,
                span: SourceSpan(start: contentScanner.location, end: markerLine.span.end),
                fullSpanEnd: markerLine.fullSpan.end
            )
        ]

        func flushParagraph() {
            guard fragments.isEmpty == false else {
                return
            }
            let (text, span, fullSpan) = Self.joinFragments(fragments)
            if text.isEmpty == false {
                let inlines = MarkdownInlineParser.parse(Substring(text), startingAt: span.start)
                blocks.append(.paragraph(MarkdownParagraph(inlines: inlines, span: span, fullSpan: fullSpan)))
            }
            fragments = []
        }

        loop: while true {
            guard let line = reader.peek() else {
                break loop
            }

            if line.isBlank == true {
                let checkpoint = reader.position
                let blank = Self.consumeBlank(line, &reader)
                guard let afterRun = reader.peek() else {
                    reader.seek(to: checkpoint)
                    break loop
                }
                let afterMarker = Self.rawListMarker(afterRun)
                let absorbBySameFamily =
                    afterRun.leadingSpaceCount == itemIndent
                    && afterMarker.map { Self.sameListFamily($0.family, marker.family) } == true
                let absorbByIndent = afterRun.leadingSpaceCount >= contentIndent
                guard absorbByIndent == true || absorbBySameFamily == true else {
                    reader.seek(to: checkpoint)
                    break loop
                }
                flushParagraph()
                blocks.append(.blank(blank))
                continue loop
            }

            if let candidate = Self.rawListMarker(line) {
                if line.leadingSpaceCount >= contentIndent {
                    flushParagraph()
                    let nested = Self.parseList(line, candidate, &reader)
                    blocks.append(.list(nested))
                    continue loop
                }
                break loop
            }

            guard line.leadingSpaceCount >= contentIndent else {
                break loop
            }
            fragments.append(ContentFragment(text: line.text, terminator: line.terminator, span: line.span, fullSpanEnd: line.fullSpan.end))
            reader.advance()
        }

        flushParagraph()
        let lastConsumedLine = reader.lines[reader.position - 1]

        return MarkdownListItem(
            markerSpan: marker.markerSpan,
            indent: itemIndent,
            contentIndent: contentIndent,
            checkbox: checkbox,
            checkboxSpan: checkboxSpan,
            blocks: blocks,
            span: SourceSpan(start: markerLine.span.start, end: lastConsumedLine.span.end),
            fullSpan: SourceSpan(start: markerLine.fullSpan.start, end: lastConsumedLine.fullSpan.end)
        )
    }
}
