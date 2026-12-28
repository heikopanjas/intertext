import IntertextCore

/// Keywords, property drawers, and planning lines: the org lines that carry metadata and IDs.
extension OrgBlockParser {
    private static let planningPrefixes = ["SCHEDULED:", "DEADLINE:", "CLOSED:"]

    // MARK: - Keywords

    /// Parses a `#+KEY: value` line. `#+BEGIN_SRC` and other `#+` lines without a colon after
    /// the key are not keywords.
    static func parseKeyword(_ line: SourceLine) -> OrgKeyword? {
        var scanner = SourceScanner(line.text, startingAt: line.span.start)
        scanner.advance(while: { $0 == " " })
        guard scanner.match("#+") == true else {
            return nil
        }
        let keyStart = scanner.location
        let key = scanner.advance(while: { $0 != ":" && $0.isWhitespace == false })
        let keySpan = scanner.span(from: keyStart)
        guard key.isEmpty == false else {
            return nil
        }
        guard scanner.matchCharacter(":") == true else {
            return nil
        }
        let value = scanner.scanTrimmedRest()
        return OrgKeyword(key: String(key), value: String(value.text), keySpan: keySpan, valueSpan: value.span, span: line.span, fullSpan: line.fullSpan)
    }

    /// Consumes consecutive keyword lines. The trailing affiliated keywords of the run are
    /// marked attached when the next line starts a paragraph, list, or source block; org
    /// requires them to sit directly above their element. `#+TRANSCLUDE:` lines become
    /// transclusion nodes.
    static func parseKeywordRun(_ reader: inout LineReader, configuration: OrgParserConfiguration) -> [OrgNode] {
        var keywords: [OrgKeyword] = []
        var lines: [SourceLine] = []
        while let line = reader.peek(), let keyword = Self.parseKeyword(line) {
            keywords.append(keyword)
            lines.append(line)
            reader.advance()
        }
        if let next = reader.peek() {
            if Self.startsAttachableElement(next, configuration: configuration) == true {
                var index = keywords.count - 1
                while index >= 0, OrgKeyword.isAffiliated(key: keywords[index].key) == true {
                    keywords[index].isAttachedToNextElement = true
                    index -= 1
                }
            }
        }
        return zip(keywords, lines).map { keyword, line in
            if keyword.key.uppercased() == "TRANSCLUDE" {
                return .transclusion(Self.transclusion(keyword, line: line))
            }
            return .keyword(keyword)
        }
    }

    /// The link must start the value; the rest of the value becomes the options.
    private static func transclusion(_ keyword: OrgKeyword, line: SourceLine) -> OrgTransclusion {
        var scanner = SourceScanner(line.text, startingAt: line.span.start)
        guard let valueSpan = keyword.valueSpan,
            case .link(let link)? = OrgInlineParser.parse(Substring(keyword.value), startingAt: valueSpan.start).first,
            link.span.start == valueSpan.start
        else {
            return OrgTransclusion(link: nil, options: "", optionsSpan: nil, text: String(line.text), span: line.span, fullSpan: line.fullSpan)
        }
        while scanner.location.utf8Offset < link.span.end.utf8Offset {
            scanner.advance()
        }
        let options = scanner.scanTrimmedRest()
        return OrgTransclusion(link: link, options: String(options.text), optionsSpan: options.span, text: String(line.text), span: line.span, fullSpan: line.fullSpan)
    }

    private static func startsAttachableElement(_ line: SourceLine, configuration: OrgParserConfiguration) -> Bool {
        if line.isBlank == true {
            return false
        }
        if Self.parseHeading(line, configuration: configuration) != nil {
            return false
        }
        if Self.isSourceBlockStart(line) == true {
            return true
        }
        // A table can't keep a name or ID yet. Anything else not out of scope starts a list or a paragraph.
        return Self.isTableLine(line) == false && Self.isOutOfScopeBlockStarter(line) == false
    }

    // MARK: - Headings

    /// Extends `heading` with the planning line and property drawer directly below it, when
    /// present, and advances the reader past them.
    static func attachPlanningAndDrawer(to heading: OrgHeading, _ reader: inout LineReader) -> OrgHeading {
        var heading = heading
        if let line = reader.peek(), let planning = Self.parsePlanning(line) {
            heading.planning = planning
            heading.fullSpan = SourceSpan(start: heading.fullSpan.start, end: planning.fullSpan.end)
            reader.advance()
        }
        if let drawer = Self.parsePropertyDrawer(&reader) {
            heading.propertyDrawer = drawer
            heading.fullSpan = SourceSpan(start: heading.fullSpan.start, end: drawer.fullSpan.end)
        }
        return heading
    }

    private static func parsePlanning(_ line: SourceLine) -> OrgPlanning? {
        let content = line.text.drop(while: { $0 == " " })
        guard Self.planningPrefixes.contains(where: { content.hasPrefix($0) }) == true else {
            return nil
        }
        return OrgPlanning(text: String(line.text), span: line.span, fullSpan: line.fullSpan)
    }

    // MARK: - Property drawers

    /// Parses a property drawer starting at the reader's current line and advances past it.
    /// Returns `nil` without advancing unless every line up to `:END:` is a property line.
    static func parsePropertyDrawer(_ reader: inout LineReader) -> OrgPropertyDrawer? {
        guard let beginLine = reader.peek(), Self.isDrawerDelimiter(beginLine, name: "PROPERTIES") == true else {
            return nil
        }
        var properties: [OrgProperty] = []
        var offset = 1
        while let line = reader.peek(offset) {
            if Self.isDrawerDelimiter(line, name: "END") == true {
                for _ in 0 ... offset {
                    reader.advance()
                }
                return OrgPropertyDrawer(
                    properties: properties,
                    beginSpan: beginLine.span,
                    endSpan: line.span,
                    span: SourceSpan(start: beginLine.span.start, end: line.span.end),
                    fullSpan: SourceSpan(start: beginLine.fullSpan.start, end: line.fullSpan.end)
                )
            }
            guard let property = Self.parseProperty(line) else {
                return nil
            }
            properties.append(property)
            offset += 1
        }
        return nil
    }

    private static func isDrawerDelimiter(_ line: SourceLine, name: String) -> Bool {
        var scanner = SourceScanner(line.text, startingAt: line.span.start)
        scanner.advance(while: { $0 == " " })
        guard scanner.match(":\(name):", caseInsensitive: true) == true else {
            return false
        }
        scanner.advance(while: { $0 == " " })
        return scanner.isAtEnd
    }

    private static func parseProperty(_ line: SourceLine) -> OrgProperty? {
        var scanner = SourceScanner(line.text, startingAt: line.span.start)
        scanner.advance(while: { $0 == " " })
        guard scanner.matchCharacter(":") == true else {
            return nil
        }
        let nameStart = scanner.location
        let name = scanner.advance(while: { $0 != ":" && $0.isWhitespace == false })
        let nameSpan = scanner.span(from: nameStart)
        guard name.isEmpty == false else {
            return nil
        }
        guard scanner.matchCharacter(":") == true else {
            return nil
        }
        guard scanner.isAtEnd == true || scanner.current == " " else {
            return nil
        }
        let value = scanner.scanTrimmedRest()
        return OrgProperty(name: String(name), value: String(value.text), nameSpan: nameSpan, valueSpan: value.span, span: line.span)
    }
}
