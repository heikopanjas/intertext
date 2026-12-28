import IntertextCore

/// Splits org source into `OrgNode`s, line by line.
///
/// Unrecognized constructs (drawers, other `#+KEYWORD:` lines,
/// comments) route to `.unknown` rather than being absorbed into a paragraph,
/// so that adding a real node for one of them later is a contained change
/// rather than one that silently reinterprets existing paragraph text. A
/// continuation line immediately after an `.unknown` line is not merged into
/// it — it is reclassified on its own, most often becoming a paragraph.
struct OrgBlockParser {
    let configuration: OrgParserConfiguration

    func parse(_ source: String) -> [OrgNode] {
        return self.groups(source).flatMap(\.nodes)
    }

    /// The top-level nodes of `source` in groups, with each group's lookahead: one node per
    /// group, except a run of keyword lines, which is one group. `source` starts at
    /// `location`; with `resuming`, it continues a document after its first non-blank line,
    /// so no file-level property drawer is read.
    func groups(_ source: String, startingAt location: SourceLocation = .start, resuming: Bool = false) -> [NodeGroup<OrgNode>] {
        var reader = LineReader(source, startingAt: location)
        var groups: [NodeGroup<OrgNode>] = []
        var seenContent = resuming

        while let line = reader.peek() {
            reader.markFurthest()
            if line.isBlank == true {
                groups.append(NodeGroup(nodes: [.blank(Self.consumeBlank(line, &reader))], reader: reader))
                continue
            }
            // A file-level property drawer counts only as the first non-blank lines of the file.
            if seenContent == false {
                seenContent = true
                if let drawer = Self.parsePropertyDrawer(&reader) {
                    groups.append(NodeGroup(nodes: [.propertyDrawer(drawer)], reader: reader))
                    continue
                }
            }
            groups.append(NodeGroup(nodes: self.nodes(at: line, &reader), reader: reader))
        }

        return groups
    }

    /// The top-level nodes starting at `line`, the reader's current line, which isn't blank.
    private func nodes(at line: SourceLine, _ reader: inout LineReader) -> [OrgNode] {
        if let heading = Self.parseHeading(line, configuration: self.configuration) {
            reader.advance()
            return [.heading(Self.attachPlanningAndDrawer(to: heading, &reader))]
        }
        if Self.isSourceBlockStart(line) == true {
            return [.sourceBlock(Self.parseSourceBlock(line, &reader))]
        }
        if let marker = Self.listMarker(line) {
            return [.list(Self.parseList(line, marker, &reader))]
        }
        if Self.parseKeyword(line) != nil {
            return Self.parseKeywordRun(&reader, configuration: self.configuration)
        }
        if Self.isTableLine(line) == true {
            return [.table(Self.parseTable(line, &reader))]
        }
        if Self.isOutOfScopeBlockStarter(line) == true {
            reader.advance()
            return [.unknown(OrgUnknownLines(text: String(line.text), span: line.span, fullSpan: line.fullSpan))]
        }
        return [.paragraph(Self.consumeParagraph(line, &reader, configuration: self.configuration))]
    }

    // MARK: - Blank lines

    /// `firstLine` is the caller's already-peeked, already-confirmed-blank line;
    /// this function advances the reader past it and any further blank lines.
    private static func consumeBlank(_ firstLine: SourceLine, _ reader: inout LineReader) -> OrgBlankLines {
        reader.advance()
        var lastLine = firstLine
        var count = 1
        while let line = reader.peek(), line.isBlank == true {
            lastLine = line
            count += 1
            reader.advance()
        }
        return OrgBlankLines(lineCount: count, span: SourceSpan(start: firstLine.fullSpan.start, end: lastLine.fullSpan.end))
    }

    // MARK: - Paragraphs

    /// `firstLine` is the caller's already-peeked, already-confirmed-paragraph-starting
    /// line; this function advances the reader past it and any further paragraph lines.
    private static func consumeParagraph(
        _ firstLine: SourceLine,
        _ reader: inout LineReader,
        configuration: OrgParserConfiguration
    ) -> OrgParagraph {
        reader.advance()
        var lines: [SourceLine] = [firstLine]
        var lastLine = firstLine
        while let line = reader.peek(),
            line.isBlank == false,
            Self.parseHeading(line, configuration: configuration) == nil,
            Self.isSourceBlockStart(line) == false,
            Self.listMarker(line) == nil,
            Self.isTableLine(line) == false,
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
        let inlines = OrgInlineParser.parse(Substring(text), startingAt: span.start)
        return OrgParagraph(inlines: inlines, span: span, fullSpan: fullSpan)
    }

    // MARK: - Headings

    static func parseHeading(_ line: SourceLine, configuration: OrgParserConfiguration) -> OrgHeading? {
        guard line.leadingSpaceCount == 0 else {
            return nil
        }

        var scanner = SourceScanner(line.text, startingAt: line.span.start)
        let markerStart = scanner.location
        let stars = scanner.advance(while: { $0 == "*" })
        guard stars.isEmpty == false else {
            return nil
        }
        let markerSpan = scanner.span(from: markerStart)

        if scanner.isAtEnd == false {
            guard scanner.current == " " else {
                return nil
            }
            scanner.advance()
        }

        var todoKeyword: String?
        var todoKeywordSpan: SourceSpan?
        let beforeKeyword = scanner
        let keywordStart = scanner.location
        let keywordCandidate = scanner.advance(while: { $0 != " " })
        if keywordCandidate.isEmpty == false, configuration.todoKeywords.contains(String(keywordCandidate)) == true {
            todoKeyword = String(keywordCandidate)
            todoKeywordSpan = scanner.span(from: keywordStart)
            if scanner.current == " " {
                scanner.advance()
            }
        }
        else {
            scanner = beforeKeyword
        }

        let restStart = scanner.location
        let restStartIndex = scanner.index

        var words: [HeadingWord] = []
        while scanner.isAtEnd == false {
            scanner.advance(while: { $0 == " " })
            guard scanner.isAtEnd == false else {
                break
            }
            let wordStart = scanner.location
            let wordStartIndex = scanner.index
            let wordText = scanner.advance(while: { $0 != " " })
            words.append(HeadingWord(text: wordText, startIndex: wordStartIndex, endIndex: scanner.index, start: wordStart, end: scanner.location))
        }

        // Tags end the line; a statistics cookie starts or ends what remains. Both stay out of the title.
        var titleWords = ArraySlice(words)
        var tags: [String] = []
        var tagsSpan: SourceSpan?
        if let lastWord = words.last, let parsedTags = Self.parseTagsRun(lastWord.text) {
            tags = parsedTags
            tagsSpan = SourceSpan(start: lastWord.start, end: lastWord.end)
            titleWords = titleWords.dropLast()
        }
        var progress: ProgressCookie?
        var trimsStart = false
        if let first = titleWords.first, let kind = ProgressCookie.kind(of: first.text) {
            progress = ProgressCookie(kind: kind, span: SourceSpan(start: first.start, end: first.end))
            titleWords = titleWords.dropFirst()
            trimsStart = true
        }
        else if let last = titleWords.last, let kind = ProgressCookie.kind(of: last.text) {
            progress = ProgressCookie(kind: kind, span: SourceSpan(start: last.start, end: last.end))
            titleWords = titleWords.dropLast()
        }
        let trimsEnd = titleWords.endIndex != words.endIndex

        let titleText: Substring
        let titleSpan: SourceSpan
        if let first = titleWords.first, let last = titleWords.last {
            let startIndex = trimsStart == true ? first.startIndex : restStartIndex
            let endIndex = trimsEnd == true ? last.endIndex : scanner.index
            titleText = line.text[startIndex ..< endIndex]
            titleSpan = SourceSpan(start: trimsStart == true ? first.start : restStart, end: trimsEnd == true ? last.end : scanner.location)
        }
        else if trimsStart == true || trimsEnd == true {
            titleText = line.text[restStartIndex ..< restStartIndex]
            titleSpan = SourceSpan(start: restStart, end: restStart)
        }
        else {
            titleText = line.text[restStartIndex ..< scanner.index]
            titleSpan = SourceSpan(start: restStart, end: scanner.location)
        }

        let title: [OrgInline] = titleText.isEmpty == true ? [] : OrgInlineParser.parse(titleText, startingAt: titleSpan.start)

        return OrgHeading(
            level: stars.count,
            markerSpan: markerSpan,
            todoKeyword: todoKeyword,
            todoKeywordSpan: todoKeywordSpan,
            title: title,
            titleSpan: titleSpan,
            tags: tags,
            tagsSpan: tagsSpan,
            progress: progress,
            span: line.span,
            fullSpan: line.fullSpan
        )
    }

    /// One space-separated word of a heading line after the TODO keyword.
    private struct HeadingWord {
        let text: Substring
        let startIndex: Substring.Index
        let endIndex: Substring.Index
        let start: SourceLocation
        let end: SourceLocation
    }

    private static func parseTagsRun(_ text: Substring) -> [String]? {
        guard text.count >= 3, text.hasPrefix(":") == true, text.hasSuffix(":") == true else {
            return nil
        }
        // Dropping the first and last of a string with count >= 3 always
        // leaves at least one character, so `inner` is never empty here.
        let inner = text.dropFirst().dropLast()

        var tags: [String] = []
        for part in inner.split(separator: ":", omittingEmptySubsequences: false) {
            guard part.isEmpty == false, part.allSatisfy(Self.isOrgTagCharacter) == true else {
                return nil
            }
            tags.append(String(part))
        }
        return tags
    }

    private static func isOrgTagCharacter(_ character: Character) -> Bool {
        return character.isASCII == true
            && (character.isLetter == true || character.isNumber == true || character == "_" || character == "@" || character == "#" || character == "%")
    }

    // MARK: - Source blocks

    static func isSourceBlockStart(_ line: SourceLine) -> Bool {
        var scanner = SourceScanner(line.text, startingAt: line.span.start)
        scanner.advance(while: { $0 == " " })
        guard scanner.match("#+begin_src", caseInsensitive: true) == true else {
            return false
        }
        return scanner.isAtEnd == true || scanner.current == " "
    }

    /// `beginLine` is the caller's already-peeked, already-confirmed-source-block-start
    /// line; this function advances the reader past it and the block's body/end.
    private static func parseSourceBlock(_ beginLine: SourceLine, _ reader: inout LineReader) -> OrgSourceBlock {
        var scanner = SourceScanner(beginLine.text, startingAt: beginLine.span.start)
        scanner.advance(while: { $0 == " " })
        _ = scanner.match("#+begin_src", caseInsensitive: true)
        if scanner.isAtEnd == false {
            scanner.advance()
        }

        let argsStartIndex = scanner.index
        let argsStart = scanner.location
        scanner.advanceToEnd()
        let headerArguments = beginLine.text[argsStartIndex ..< scanner.index]
        let headerArgumentsSpan: SourceSpan? = headerArguments.isEmpty == true ? nil : SourceSpan(start: argsStart, end: scanner.location)

        let indentation = beginLine.leadingSpaceCount
        let beginSpan = beginLine.span
        let beginFullSpan = beginLine.fullSpan
        reader.advance()

        var bodyLines: [SourceLine] = []
        var endSpan: SourceSpan?
        var endFullSpan: SourceSpan?

        while let line = reader.peek() {
            var endScanner = SourceScanner(line.text, startingAt: line.span.start)
            endScanner.advance(while: { $0 == " " })
            if endScanner.match("#+end_src", caseInsensitive: true) == true, endScanner.isAtEnd == true || endScanner.current == " " {
                endSpan = line.span
                endFullSpan = line.fullSpan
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

        let contentEnd = endSpan?.end ?? bodyLines.last?.span.end ?? beginSpan.end
        let fullEnd = endFullSpan?.end ?? bodyLines.last?.fullSpan.end ?? beginFullSpan.end

        return OrgSourceBlock(
            headerArguments: String(headerArguments),
            headerArgumentsSpan: headerArgumentsSpan,
            body: body,
            bodySpan: bodySpan,
            indentation: indentation,
            beginSpan: beginSpan,
            endSpan: endSpan,
            span: SourceSpan(start: beginSpan.start, end: contentEnd),
            fullSpan: SourceSpan(start: beginFullSpan.start, end: fullEnd)
        )
    }

    // MARK: - Out-of-scope constructs

    static func isOutOfScopeBlockStarter(_ line: SourceLine) -> Bool {
        let content = line.text.drop(while: { $0 == " " })
        guard let first = content.first else {
            return false
        }

        switch first {
            case ":":
                return Self.isDrawerLine(content)
            case "#":
                if content.hasPrefix("#+") == true {
                    return true
                }
                let afterHash = content.dropFirst()
                return afterHash.isEmpty == true || afterHash.first == " "
            default:
                return false
        }
    }

    /// Matches both drawer delimiters (`:PROPERTIES:`, `:END:`) and property
    /// lines within one (`:CUSTOM_ID: foo`) — anything shaped `:NAME:...`.
    private static func isDrawerLine(_ content: Substring) -> Bool {
        let rest = content.dropFirst()
        guard let closeIndex = rest.firstIndex(of: ":") else {
            return false
        }
        let name = rest[..<closeIndex]
        return name.isEmpty == false && name.allSatisfy { $0.isLetter == true || $0.isNumber == true || $0 == "_" } == true
    }

    // MARK: - Lists

    /// One physical line's list-marker shape, if any: the family (marker
    /// character for unordered, delimiter character *and the item's own
    /// written number* for ordered — a change of either always starts a new
    /// list rather than continuing one), the marker's own span, and the
    /// column item content starts at (indent + marker length + the actual
    /// run of spaces following it, not hardcoded to exactly one).
    ///
    /// The ordered number lives on the `Family` case itself, not a separate
    /// `Int?` field, so "ordered but no number" is unrepresentable rather
    /// than defended against — that alternative shape left a `?? 1`
    /// fallback in `parseList` that could never actually execute.
    ///
    /// No indentation cap — org allows indented top-level lists, and nested
    /// items sit well past any top-level threshold.
    private struct ListMarkerMatch {
        enum Family {
            case unordered(Character)
            case ordered(delimiter: Character, number: Int)
        }
        let family: Family
        let markerSpan: SourceSpan
        let contentIndent: Int
    }

    /// Whether two markers continue the *same* list — same marker character
    /// for unordered, same delimiter for ordered, deliberately ignoring the
    /// ordered number: items numbered "5." then "6." (or "1." then "1.")
    /// are still one list, not a new one starting every item.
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

    private static func listMarker(_ line: SourceLine) -> ListMarkerMatch? {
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
            // A digit run too long to fit an Int is vanishingly unlikely to
            // be an intentional list marker; treat it as not one at all.
            return nil
        }
        return ListMarkerMatch(family: .ordered(delimiter: delimiter, number: number), markerSpan: markerSpan, contentIndent: scanner.location.column - 1)
    }

    /// A content-bearing fragment feeding an item's paragraph accumulator —
    /// either the marker line's own trailing suffix, or a whole continuation
    /// line, joined the same raw, unstripped way `consumeParagraph` joins
    /// wrapped lines. Stripping each continuation line's leading
    /// `contentIndent` before joining would reintroduce exactly the gaps
    /// that make "seed once, advance sequentially" invalid for the inline
    /// parser — see `consumeParagraph`'s identical concatenation.
    private struct ContentFragment {
        let text: Substring
        let terminator: Substring
        let span: SourceSpan
        /// `span.end` plus this fragment's own terminator — used only when
        /// this fragment is the last one in the join.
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
    private static func parseList(_ firstLine: SourceLine, _ firstMarker: ListMarkerMatch, _ reader: inout LineReader) -> OrgList {
        let listIndent = firstLine.leadingSpaceCount
        var items: [OrgListItem] = []
        var currentLine = firstLine
        var currentMarker = firstMarker

        while true {
            items.append(Self.parseListItem(currentLine, currentMarker, &reader))
            guard let nextLine = reader.peek(),
                nextLine.leadingSpaceCount == listIndent,
                let nextMarker = Self.listMarker(nextLine),
                Self.sameListFamily(nextMarker.family, firstMarker.family) == true
            else {
                break
            }
            currentLine = nextLine
            currentMarker = nextMarker
        }

        let lastConsumedLine = reader.lines[reader.position - 1]
        let kind: OrgListKind
        switch firstMarker.family {
            case .unordered(let marker):
                kind = .unordered(marker: marker)
            case .ordered(let delimiter, let number):
                kind = .ordered(delimiter: delimiter, start: number)
        }
        return OrgList(
            kind: kind,
            items: items,
            span: SourceSpan(start: firstLine.span.start, end: lastConsumedLine.span.end),
            fullSpan: SourceSpan(start: firstLine.fullSpan.start, end: lastConsumedLine.fullSpan.end)
        )
    }

    /// The checkbox `text` starts with: `[ ]`, `[X]`, `[x]`, or `[-]`, followed by a space or
    /// the end of the line.
    private static func checkbox(at text: Substring) -> CheckboxState? {
        let characters = Array(text.prefix(4))
        guard characters.count >= 3, characters[0] == "[", characters[2] == "]", characters.count == 3 || characters[3] == " " else {
            return nil
        }
        switch characters[1] {
            case " ":
                return .unchecked
            case "X", "x":
                return .checked
            case "-":
                return .partial
            default:
                return nil
        }
    }

    /// The statistics cookie of a list item's first line, as its first or last word, and the
    /// line's content without it, starting at `scanner`. A leading cookie moves the content's
    /// start past it. A trailing one splits the line: `head` is the text before it, and the
    /// fragment is what follows it, so continuation lines still join contiguously.
    private static func firstLineContent(
        of line: SourceLine,
        from scanner: inout SourceScanner
    ) -> (progress: ProgressCookie?, head: ContentFragment?, fragment: ContentFragment) {
        var wordScanner = scanner
        var words: [(start: SourceScanner, end: SourceScanner, text: Substring)] = []
        while wordScanner.isAtEnd == false {
            let start = wordScanner
            let text = wordScanner.advance(while: { $0 != " " })
            words.append((start, wordScanner, text))
            wordScanner.advance(while: { $0 == " " })
        }
        func fragment(from start: SourceScanner) -> ContentFragment {
            return ContentFragment(
                text: line.text[start.index...], terminator: line.terminator, span: SourceSpan(start: start.location, end: line.span.end),
                fullSpanEnd: line.fullSpan.end)
        }
        if let first = words.first, let kind = ProgressCookie.kind(of: first.text) {
            scanner = first.end
            scanner.advance(while: { $0 == " " })
            return (ProgressCookie(kind: kind, span: SourceSpan(start: first.start.location, end: first.end.location)), nil, fragment(from: scanner))
        }
        guard words.count >= 2, let last = words.last, let kind = ProgressCookie.kind(of: last.text) else {
            return (nil, nil, fragment(from: scanner))
        }
        let prior = words[words.count - 2].end
        let head = ContentFragment(
            text: line.text[scanner.index ..< prior.index], terminator: "", span: SourceSpan(start: scanner.location, end: prior.location),
            fullSpanEnd: prior.location)
        return (ProgressCookie(kind: kind, span: SourceSpan(start: last.start.location, end: last.end.location)), head, fragment(from: last.end))
    }

    /// `markerLine`/`marker` are the caller's already-peeked,
    /// already-confirmed-item-starting line and its marker; this function
    /// advances the reader past everything belonging to this one item —
    /// wrapped paragraph text, tables, and any nested sublists — stopping at (without
    /// consuming) whatever line ends it.
    private static func parseListItem(_ markerLine: SourceLine, _ marker: ListMarkerMatch, _ reader: inout LineReader) -> OrgListItem {
        let itemIndent = markerLine.leadingSpaceCount
        let contentIndent = marker.contentIndent
        reader.advance()

        var blocks: [OrgNode] = []
        // Seed a fresh scanner at the marker line's own start and advance it
        // exactly `contentIndent` characters — the sound, single-line use of
        // "seed, don't offset" (mirrors how `parseHeading` strips leading
        // stars), not to be confused with stripping *continuation* lines
        // below, which must stay raw and unstripped.
        var contentScanner = SourceScanner(markerLine.text, startingAt: markerLine.span.start)
        for _ in 0 ..< contentIndent {
            contentScanner.advance()
        }
        var checkbox: CheckboxState?
        var checkboxSpan: SourceSpan?
        if let state = Self.checkbox(at: markerLine.text[contentScanner.index...]) {
            let checkboxStart = contentScanner.location
            for _ in 0 ..< 3 {
                contentScanner.advance()
            }
            checkbox = state
            checkboxSpan = contentScanner.span(from: checkboxStart)
            contentScanner.advance(while: { $0 == " " })
        }
        let (progress, head, firstFragment) = Self.firstLineContent(of: markerLine, from: &contentScanner)
        // A cookie that ends the first line splits it: the text before the cookie is parsed on its own, so the paragraph's
        // inlines skip the cookie's bytes while every later position still counts from the source.
        var headFragment = head
        var fragments: [ContentFragment] = [firstFragment]

        func flushParagraph() {
            let groups = (headFragment.map { [[$0]] } ?? []) + (fragments.isEmpty == true ? [] : [fragments])
            headFragment = nil
            fragments = []
            let joined = groups.map(Self.joinFragments)
            guard let first = joined.first, let last = joined.last, joined.contains(where: { $0.text.isEmpty == false }) == true else {
                return
            }
            var inlines: [OrgInline] = []
            for part in joined where part.text.isEmpty == false {
                inlines += OrgInlineParser.parse(Substring(part.text), startingAt: part.span.start)
            }
            let span = SourceSpan(start: first.span.start, end: last.span.end)
            let fullSpan = SourceSpan(start: first.span.start, end: last.fullSpan.end)
            blocks.append(.paragraph(OrgParagraph(inlines: inlines, span: span, fullSpan: fullSpan)))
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
                let afterMarker = Self.listMarker(afterRun)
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

            if let candidate = Self.listMarker(line) {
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
            if Self.isTableLine(line) == true {
                flushParagraph()
                blocks.append(.table(Self.parseTable(line, indentation: contentIndent, &reader)))
                continue loop
            }
            fragments.append(ContentFragment(text: line.text, terminator: line.terminator, span: line.span, fullSpanEnd: line.fullSpan.end))
            reader.advance()
        }

        flushParagraph()
        let lastConsumedLine = reader.lines[reader.position - 1]

        return OrgListItem(
            markerSpan: marker.markerSpan,
            indent: itemIndent,
            contentIndent: contentIndent,
            checkbox: checkbox,
            checkboxSpan: checkboxSpan,
            progress: progress,
            blocks: blocks,
            span: SourceSpan(start: markerLine.span.start, end: lastConsumedLine.span.end),
            fullSpan: SourceSpan(start: markerLine.fullSpan.start, end: lastConsumedLine.fullSpan.end)
        )
    }
}
