import IntertextCore

/// Parses `[[target]]` / `[[target][label]]` links, `*bold*`/`/italic/`/
/// `_underline_`/`+strikethrough+` emphasis, and `~code~`/`=verbatim=`
/// literal spans out of a prose region (a heading title or a paragraph's
/// text), leaving everything else as `.text` runs.
///
/// The scanner is seeded with the region's absolute start location and only
/// ever increments, so every span it produces is already absolute — there is
/// no offset arithmetic, and therefore no place for it to drift. A
/// construct's content may itself contain a line break, since a paragraph's
/// text can span multiple physical lines.
enum OrgInlineParser {
    static func parse(_ text: Substring, startingAt location: SourceLocation) -> [OrgInline] {
        var scanner = SourceScanner(text, startingAt: location)
        var hasLabelEnd = true
        return Self.parseInlines(&scanner, within: [], hasLabelEnd: &hasLabelEnd)
    }

    /// One emphasis/literal marker character an enclosing call is waiting to
    /// close on. Innermost last. org has no multi-character delimiter runs
    /// like Markdown's `**`, so the character alone identifies a marker.
    private struct OpenDelimiter: Equatable {
        let character: Character
        /// Where the enclosing emphasis's content starts.
        let contentStart: Substring.Index
    }

    /// Characters org-mode allows immediately before an opening marker,
    /// besides whitespace (which includes line breaks, so "start of a new
    /// line within the region" is handled for free).
    private static let emphasisPreChars: Set<Character> = ["-", "(", "[", "{", "'", "\""]
    /// Characters org-mode allows immediately after a closing marker,
    /// besides whitespace.
    private static let emphasisPostChars: Set<Character> = ["-", ".", ",", ":", "!", "?", ";", "'", "\"", ")", "}", "["]

    /// Scans until `open`'s cursor reaches an enclosing call's own closer, or
    /// end of region. The closer test always runs before dispatch: every
    /// marker recognized here also closes itself, so if dispatch ran first, a
    /// nested call would mistake its parent's closer for a fresh opener and
    /// consume it, degrading the parent to literal text.
    ///
    /// `hasLabelEnd` turns `false` once the rest of the region is known to have no `]]`, so a
    /// text full of unfinished links isn't searched to its end for each of them.
    private static func parseInlines(_ scanner: inout SourceScanner, within open: [OpenDelimiter], hasLabelEnd: inout Bool) -> [OrgInline] {
        var result: [OrgInline] = []
        var runStart = scanner.location
        var runStartIndex = scanner.index

        while scanner.isAtEnd == false {
            if open.contains(where: { $0.character == scanner.current }) {
                break
            }

            if scanner.current == "[", scanner.peek(1) == "[" {
                let beforeAttempt = scanner
                if let link = Self.parseLink(&scanner, hasLabelEnd: &hasLabelEnd) {
                    Self.commit(.link(link), into: &result, runStart: &runStart, runStartIndex: &runStartIndex, before: beforeAttempt, in: scanner)
                    continue
                }
                scanner = beforeAttempt
                scanner.advance()
                continue
            }

            if let marker = scanner.current.flatMap(OrgEmphasisMarker.init(character:)) {
                let beforeAttempt = scanner
                if let emphasis = Self.parseEmphasis(&scanner, hasLabelEnd: &hasLabelEnd, marker: marker, within: open) {
                    Self.commit(.emphasis(emphasis), into: &result, runStart: &runStart, runStartIndex: &runStartIndex, before: beforeAttempt, in: scanner)
                    continue
                }
                scanner = beforeAttempt
                scanner.advance()
                continue
            }

            if let marker = scanner.current.flatMap(OrgLiteralMarker.init(character:)) {
                let beforeAttempt = scanner
                if let literal = Self.parseLiteral(&scanner, marker: marker, within: open) {
                    Self.commit(.literal(literal), into: &result, runStart: &runStart, runStartIndex: &runStartIndex, before: beforeAttempt, in: scanner)
                    continue
                }
                scanner = beforeAttempt
                scanner.advance()
                continue
            }

            scanner.advance()
        }

        if runStartIndex < scanner.index {
            let chunk = scanner.text[runStartIndex ..< scanner.index]
            result.append(.text(OrgText(text: String(chunk), span: SourceSpan(start: runStart, end: scanner.location))))
        }

        return result
    }

    /// Flushes `[runStartIndex, checkpoint.index)` as a `.text` node (if
    /// non-empty), appends `node`, and resets the run trackers to resume at
    /// `scanner`'s current position.
    private static func commit(
        _ node: OrgInline,
        into result: inout [OrgInline],
        runStart: inout SourceLocation,
        runStartIndex: inout Substring.Index,
        before checkpoint: SourceScanner,
        in scanner: SourceScanner
    ) -> Void {
        if runStartIndex < checkpoint.index {
            let chunk = scanner.text[runStartIndex ..< checkpoint.index]
            result.append(.text(OrgText(text: String(chunk), span: SourceSpan(start: runStart, end: checkpoint.location))))
        }
        result.append(node)
        runStart = scanner.location
        runStartIndex = scanner.index
    }

    /// Assumes the scanner is positioned at `[[`. Returns `nil` — without
    /// having committed any state the caller can observe, since `scanner` is
    /// `inout` on a copy the caller discards on failure — if the link is not
    /// well-formed.
    ///
    /// As in org, a target has brackets only behind a backslash (see `OrgLinkEscape`), and a
    /// label ends at the first `]]`, so it may hold single brackets.
    private static func parseLink(_ scanner: inout SourceScanner, hasLabelEnd: inout Bool) -> OrgLink? {
        let linkStart = scanner.location
        scanner.advance()  // first [
        scanner.advance()  // second [

        let targetStartIndex = scanner.index
        let targetStart = scanner.location
        // An unescaped `[` aborts the attempt rather than being absorbed into
        // the target — otherwise "[[unterminated then [[real]]" would
        // parse as one link with a nonsensical target instead of retrying.
        while let character = scanner.current, character != "]", character != "[" {
            var backslashes = 0
            while scanner.current == "\\" {
                scanner.advance()
                backslashes += 1
            }
            if backslashes.isMultiple(of: 2) == false || character != "\\" {
                scanner.advance()
            }
        }
        // As in org, `[[]]` is text.
        guard scanner.current == "]", targetStartIndex < scanner.index else {
            return nil
        }
        let target = String(scanner.text[targetStartIndex ..< scanner.index])
        let targetSpan = SourceSpan(start: targetStart, end: scanner.location)
        scanner.advance()  // closing ] of the target

        if scanner.matchCharacter("]") == true {
            return OrgLink(
                target: target,
                targetSpan: targetSpan,
                label: [],
                labelSpan: nil,
                span: SourceSpan(start: linkStart, end: scanner.location)
            )
        }

        guard hasLabelEnd == true, scanner.matchCharacter("[") == true else {
            return nil
        }
        let labelStartIndex = scanner.index
        let labelStart = scanner.location
        while scanner.isAtEnd == false, scanner.current != "]" || scanner.peek(1) != "]" {
            scanner.advance()
        }
        guard scanner.isAtEnd == false else {
            hasLabelEnd = false
            return nil
        }
        let labelText = scanner.text[labelStartIndex ..< scanner.index]
        let labelEnd = scanner.location
        scanner.advance()  // first closing ] of the label
        scanner.advance()  // second closing ]

        let labelSpan = SourceSpan(start: labelStart, end: labelEnd)
        // The raw scan above ends at the first `]]`, and every link needs one, so
        // `labelText` can never hold a link — unlike Markdown labels, org labels need
        // neither an `allowsLink` flag nor a depth cap to recurse safely.
        var labelScanner = SourceScanner(labelText, startingAt: labelStart)
        var labelHasLabelEnd = false
        let label: [OrgInline] = labelText.isEmpty == true ? [] : Self.parseInlines(&labelScanner, within: [], hasLabelEnd: &labelHasLabelEnd)
        return OrgLink(
            target: target,
            targetSpan: targetSpan,
            label: label,
            labelSpan: labelText.isEmpty == true ? nil : labelSpan,
            span: SourceSpan(start: linkStart, end: scanner.location)
        )
    }

    /// Assumes the scanner is positioned at `marker.character`. Returns
    /// `nil` — without the caller observing any state change, since
    /// `scanner` is `inout` on a copy the caller discards on failure — if
    /// the span is not well-formed.
    private static func parseEmphasis(_ scanner: inout SourceScanner, hasLabelEnd: inout Bool, marker: OrgEmphasisMarker, within open: [OpenDelimiter]) -> OrgEmphasis? {
        let character = marker.character
        // No "already open" guard is needed here: `parseInlines`'s own
        // closer test runs before dispatch, so this function is never even
        // called with a `marker.character` that is already in `open` — the
        // loop would have broken on it first. That is also what keeps
        // recursion bounded: a marker can only be pushed once at a time, and
        // there are exactly four org markers, so depth never exceeds 4.
        guard Self.hasValidOrgPreChar(scanner, within: open) else {
            return nil
        }

        let start = scanner.location
        scanner.advance()  // opening marker

        // A marker immediately followed by the same marker is not an opener.
        // Combined with the non-whitespace check below, this guarantees
        // non-empty content whenever a closer is later found, so there is no
        // separate (and separately-untestable) empty-content branch here —
        // unlike Markdown, which has no such rule and needs one explicitly.
        guard scanner.current != character else {
            return nil
        }
        guard let firstContentCharacter = scanner.current, firstContentCharacter.isWhitespace == false else {
            return nil
        }

        let contentStart = scanner.location
        let contentStartIndex = scanner.index
        var innerOpen = open
        innerOpen.append(OpenDelimiter(character: character, contentStart: contentStartIndex))
        let children = Self.parseInlines(&scanner, within: innerOpen, hasLabelEnd: &hasLabelEnd)

        guard scanner.current == character else {
            return nil
        }
        guard let lastContentCharacter = scanner.text[contentStartIndex ..< scanner.index].last, lastContentCharacter.isWhitespace == false else {
            return nil
        }

        let contentEnd = scanner.location
        scanner.advance()  // closing marker
        guard Self.hasValidOrgPostChar(scanner, within: open) else {
            return nil
        }

        return OrgEmphasis(
            marker: marker,
            children: children,
            contentSpan: SourceSpan(start: contentStart, end: contentEnd),
            span: SourceSpan(start: start, end: scanner.location)
        )
    }

    /// Assumes the scanner is positioned at `marker.character`. Returns
    /// `nil` under the same no-observable-state-change contract as
    /// `parseEmphasis`. Unlike emphasis, the content is never re-parsed as
    /// inline nodes — org keeps it byte-for-byte, so e.g. `~[[a][b]]~` never
    /// parses a link.
    private static func parseLiteral(_ scanner: inout SourceScanner, marker: OrgLiteralMarker, within open: [OpenDelimiter]) -> OrgLiteral? {
        let character = marker.character
        guard Self.hasValidOrgPreChar(scanner, within: open) else {
            return nil
        }

        let start = scanner.location
        scanner.advance()  // opening marker

        guard let firstContentCharacter = scanner.current, firstContentCharacter.isWhitespace == false, firstContentCharacter != character else {
            return nil
        }

        let contentStartIndex = scanner.index
        let contentStart = scanner.location
        scanner.advance(while: { $0 != character })
        guard scanner.current == character else {
            return nil
        }
        guard let lastContentCharacter = scanner.text[contentStartIndex ..< scanner.index].last, lastContentCharacter.isWhitespace == false else {
            return nil
        }

        let contentEnd = scanner.location
        let text = String(scanner.text[contentStartIndex ..< scanner.index])
        scanner.advance()  // closing marker
        guard Self.hasValidOrgPostChar(scanner, within: open) else {
            return nil
        }

        return OrgLiteral(marker: marker, text: text, contentSpan: SourceSpan(start: contentStart, end: contentEnd), span: SourceSpan(start: start, end: scanner.location))
    }

    /// Emphasis content is a region of its own, as in Emacs: a marker at its start or end needs no other character beside it, so
    /// `/*both*/` is bold italic.
    private static func hasValidOrgPreChar(_ scanner: SourceScanner, within open: [OpenDelimiter]) -> Bool {
        guard scanner.index > scanner.text.startIndex, scanner.index != open.last?.contentStart else {
            return true
        }
        let previous = scanner.text[scanner.text.index(before: scanner.index)]
        return previous.isWhitespace == true || Self.emphasisPreChars.contains(previous) == true
    }

    private static func hasValidOrgPostChar(_ scanner: SourceScanner, within open: [OpenDelimiter]) -> Bool {
        guard let next = scanner.current, next != open.last?.character else {
            return true
        }
        return next.isWhitespace == true || Self.emphasisPostChars.contains(next) == true
    }
}
