import IntertextCore

/// Parses `[label](destination "title")` links, `*em*`/`_em_`/`**strong**`/
/// `__strong__` emphasis, and `` `code` `` inline code spans out of a prose
/// region (a heading title or a paragraph's text), leaving everything else
/// as `.text` runs.
///
/// Mirrors `OrgInlineParser`'s seed-and-only-increment scanning discipline:
/// every span produced is already absolute, so there is no offset
/// arithmetic and no place for it to drift.
///
/// This is a simplified, not spec-complete, implementation of CommonMark
/// emphasis: it does not implement the full left/right-flanking delimiter-run
/// algorithm or the rule-of-three multiple-of-3 constraint. It handles
/// `**strong**`/`__strong__`/`*em*`/`_em_` with straightforward delimiter
/// matching, rejects intraword `_`, and leaves unmatched delimiters as
/// literal text.
enum MarkdownInlineParser {
    static func parse(_ text: Substring, startingAt location: SourceLocation) -> [MarkdownInline] {
        var scanner = SourceScanner(text, startingAt: location)
        return Self.parseInlines(&scanner, within: [], allowsLink: true)
    }

    /// One delimiter run an enclosing call is waiting to close on. Innermost
    /// last. `length` is 1 or 2 — Markdown emphasis never needs more, since a
    /// run of 3+ always opens as length 2 and leaves the remainder as
    /// ordinary content for the next iteration to re-measure.
    private struct OpenDelimiter: Equatable {
        let character: Character
        let length: Int
    }

    /// Scans until `open`'s cursor reaches an enclosing call's own closer, or
    /// end of region. The closer test always runs before dispatch, for the
    /// same reason as `OrgInlineParser`: every marker recognized here also
    /// closes itself.
    ///
    /// `allowsLink` is `false` only while parsing a link's label — CommonMark
    /// forbids links nesting inside link labels, which bounds label-nesting
    /// depth at 1 without needing a depth cap (org needs neither, since its
    /// label-boundary scan already excludes raw `[`).
    private static func parseInlines(_ scanner: inout SourceScanner, within open: [OpenDelimiter], allowsLink: Bool) -> [MarkdownInline] {
        var result: [MarkdownInline] = []
        var runStart = scanner.location
        var runStartIndex = scanner.index

        while scanner.isAtEnd == false {
            if open.contains(where: { Self.matchesDelimiter(scanner, character: $0.character, length: $0.length) }) {
                break
            }

            if scanner.current == "`" {
                let beforeAttempt = scanner
                if let codeSpan = Self.parseCodeSpan(&scanner) {
                    Self.commit(.codeSpan(codeSpan), into: &result, runStart: &runStart, runStartIndex: &runStartIndex, before: beforeAttempt, in: scanner)
                    continue
                }
                scanner = beforeAttempt
                scanner.advance()
                continue
            }

            // Intertext's ID and transclusion comments; any other comment stays text. Not inside
            // link labels, where they would make no sense.
            if allowsLink == true, scanner.current == "<" {
                let beforeAttempt = scanner
                if let comment = MarkdownCommentScanner.idComment(&scanner) {
                    Self.commit(.idComment(comment), into: &result, runStart: &runStart, runStartIndex: &runStartIndex, before: beforeAttempt, in: scanner)
                    continue
                }
                if let marker = MarkdownCommentScanner.transclusionMarker(&scanner) {
                    Self.commit(.transclusionMarker(marker), into: &result, runStart: &runStart, runStartIndex: &runStartIndex, before: beforeAttempt, in: scanner)
                    continue
                }
                scanner.advance()
                continue
            }

            // An image marker (`![alt](src)`) is not a link; leave it as text.
            if allowsLink == true, scanner.current == "[", Self.isImageMarker(scanner) == false {
                let beforeAttempt = scanner
                if let link = Self.parseLink(&scanner) {
                    Self.commit(.link(link), into: &result, runStart: &runStart, runStartIndex: &runStartIndex, before: beforeAttempt, in: scanner)
                    continue
                }
                scanner = beforeAttempt
                scanner.advance()
                continue
            }

            if let marker = Self.emphasisMarker(at: scanner) {
                let beforeAttempt = scanner
                if let emphasis = Self.parseEmphasis(&scanner, marker: marker, within: open, allowsLink: allowsLink) {
                    Self.commit(.emphasis(emphasis), into: &result, runStart: &runStart, runStartIndex: &runStartIndex, before: beforeAttempt, in: scanner)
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
            result.append(.text(MarkdownText(text: String(chunk), span: SourceSpan(start: runStart, end: scanner.location))))
        }

        return result
    }

    /// Flushes `[runStartIndex, checkpoint.index)` as a `.text` node (if
    /// non-empty), appends `node`, and resets the run trackers to resume at
    /// `scanner`'s current position.
    private static func commit(
        _ node: MarkdownInline,
        into result: inout [MarkdownInline],
        runStart: inout SourceLocation,
        runStartIndex: inout Substring.Index,
        before checkpoint: SourceScanner,
        in scanner: SourceScanner
    ) -> Void {
        if runStartIndex < checkpoint.index {
            let chunk = scanner.text[runStartIndex ..< checkpoint.index]
            result.append(.text(MarkdownText(text: String(chunk), span: SourceSpan(start: runStart, end: checkpoint.location))))
        }
        result.append(node)
        runStart = scanner.location
        runStartIndex = scanner.index
    }

    /// Whether the run of `character` at the scanner's cursor has at least
    /// `length` repetitions. `length` is always 1 or 2, so this never needs
    /// more than one character of lookahead beyond the cursor itself.
    private static func matchesDelimiter(_ scanner: SourceScanner, character: Character, length: Int) -> Bool {
        guard scanner.current == character else {
            return false
        }
        return length == 1 || scanner.peek(1) == character
    }

    private static func advance(_ scanner: inout SourceScanner, by count: Int) -> Void {
        for _ in 0 ..< count {
            scanner.advance()
        }
    }

    private static func isImageMarker(_ scanner: SourceScanner) -> Bool {
        guard scanner.index > scanner.text.startIndex else {
            return false
        }
        return scanner.text[scanner.text.index(before: scanner.index)] == "!"
    }

    /// `nil` for any character that isn't `*` or `_`. Once narrowed to one of
    /// those two, doubling is the only remaining question, so this always
    /// succeeds — unlike a general `(Character, Int) -> Marker?` mapping,
    /// which would need a `default: return nil` case that could never
    /// actually be reached from this call site.
    private static func emphasisMarker(at scanner: SourceScanner) -> MarkdownEmphasisMarker? {
        let doubled = scanner.peek(1) == scanner.current
        if scanner.current == "*" {
            return doubled ? .doubleAsterisk : .asterisk
        }
        if scanner.current == "_" {
            return doubled ? .doubleUnderscore : .underscore
        }
        return nil
    }

    private static func isAlphanumeric(_ character: Character) -> Bool {
        return character.isLetter == true || character.isNumber == true
    }

    /// `_` is rejected as an opener when it directly touches a letter or
    /// digit on the outside — this alone keeps "snake_case_word" and
    /// "__init__" from being parsed as emphasis, without needing CommonMark's
    /// full flanking rules.
    private static func hasValidUnderscoreOpenerPreChar(_ scanner: SourceScanner) -> Bool {
        guard scanner.index > scanner.text.startIndex else {
            return true
        }
        let previous = scanner.text[scanner.text.index(before: scanner.index)]
        return Self.isAlphanumeric(previous) == false
    }

    /// The closing-side mirror of `hasValidUnderscoreOpenerPreChar`.
    private static func hasValidUnderscoreCloserPostChar(_ scanner: SourceScanner) -> Bool {
        guard let next = scanner.current else {
            return true
        }
        return Self.isAlphanumeric(next) == false
    }

    /// Assumes the scanner is positioned at `[`. Returns `nil` — without the
    /// caller observing any state change, since `scanner` is `inout` on a
    /// copy the caller discards on failure — if the link is not well-formed.
    private static func parseLink(_ scanner: inout SourceScanner) -> MarkdownLink? {
        let linkStart = scanner.location
        scanner.advance()  // '['

        let labelStartIndex = scanner.index
        let labelStart = scanner.location
        var depth = 1
        while scanner.isAtEnd == false, depth > 0 {
            if scanner.current == "\\", scanner.peek(1) != nil {
                scanner.advance()
                scanner.advance()
                continue
            }
            if scanner.current == "[" {
                depth += 1
            }
            else if scanner.current == "]" {
                depth -= 1
                if depth == 0 {
                    break
                }
            }
            scanner.advance()
        }
        guard depth == 0, scanner.current == "]" else {
            return nil
        }
        let labelRaw = scanner.text[labelStartIndex ..< scanner.index]
        let labelSpan = SourceSpan(start: labelStart, end: scanner.location)
        scanner.advance()  // ']'

        // No whitespace is allowed between the label and the opening '('.
        guard scanner.matchCharacter("(") == true else {
            return nil
        }
        scanner.advance(while: { $0 == " " })

        let destinationStart = scanner.location
        let destination: Substring
        if scanner.matchCharacter("<") == true {
            let start = scanner.index
            scanner.advance(while: { $0 != ">" && $0.isLineTerminator == false })
            guard scanner.current == ">" else {
                return nil
            }
            destination = scanner.text[start ..< scanner.index]
            scanner.advance()  // '>'
        }
        else {
            let start = scanner.index
            var parenDepth = 0
            while let character = scanner.current, character.isWhitespace == false {
                if character == "(" {
                    parenDepth += 1
                }
                else if character == ")" {
                    guard parenDepth > 0 else {
                        break
                    }
                    parenDepth -= 1
                }
                scanner.advance()
            }
            destination = scanner.text[start ..< scanner.index]
        }
        let destinationSpan = SourceSpan(start: destinationStart, end: scanner.location)

        scanner.advance(while: { $0 == " " })

        var title: String?
        var titleSpan: SourceSpan?
        if let opening = scanner.current, opening == "\"" || opening == "'" || opening == "(" {
            let closing: Character = opening == "(" ? ")" : opening
            let titleStart = scanner.location
            scanner.advance()  // opening delimiter
            let contentStart = scanner.index
            while let character = scanner.current, character != closing {
                if character == "\\", scanner.peek(1) != nil {
                    scanner.advance()
                }
                scanner.advance()
            }
            guard scanner.current == closing else {
                return nil
            }
            title = String(scanner.text[contentStart ..< scanner.index])
            scanner.advance()  // closing delimiter
            titleSpan = SourceSpan(start: titleStart, end: scanner.location)
            scanner.advance(while: { $0 == " " })
        }

        guard scanner.matchCharacter(")") == true else {
            return nil
        }

        // CommonMark forbids a link nesting inside its own label — re-parsing
        // with `allowsLink: false` gives that for free, with no depth cap.
        var labelScanner = SourceScanner(labelRaw, startingAt: labelStart)
        let label: [MarkdownInline] = labelRaw.isEmpty == true ? [] : Self.parseInlines(&labelScanner, within: [], allowsLink: false)
        return MarkdownLink(
            label: label,
            labelSpan: labelSpan,
            destination: String(destination),
            destinationSpan: destinationSpan,
            title: title,
            titleSpan: titleSpan,
            span: SourceSpan(start: linkStart, end: scanner.location)
        )
    }

    /// Assumes the scanner is positioned at `marker.character`, and that a
    /// run of `marker.length` is present there (the caller, `emphasisMarker(at:)`,
    /// already confirmed both). Returns `nil` under the same
    /// no-observable-state-change contract as `parseLink`.
    ///
    /// A run of 3+ always opens as length 2 (strong) — the leftover
    /// asterisk(s)/underscore(s) become ordinary content, re-measured fresh
    /// on the next iteration, which is what makes "***x***" nest strong
    /// containing emphasis rather than needing special-casing.
    private static func parseEmphasis(_ scanner: inout SourceScanner, marker: MarkdownEmphasisMarker, within open: [OpenDelimiter], allowsLink: Bool) -> MarkdownEmphasis? {
        let character = marker.character
        let length = marker.length
        if character == "_", Self.hasValidUnderscoreOpenerPreChar(scanner) == false {
            return nil
        }

        let start = scanner.location
        Self.advance(&scanner, by: length)

        guard let firstContentCharacter = scanner.current, firstContentCharacter.isWhitespace == false else {
            return nil
        }

        let contentStart = scanner.location
        let contentStartIndex = scanner.index
        var innerOpen = open
        innerOpen.append(OpenDelimiter(character: character, length: length))
        let children = Self.parseInlines(&scanner, within: innerOpen, allowsLink: allowsLink)
        // Unlike org (whose "not immediately followed by the same marker"
        // opener rule makes empty content structurally impossible), Markdown
        // has no such rule, so "****" and "__" need this explicit guard —
        // without it they would silently normalize to `.strong([])`, losing
        // four source characters from the document model.
        guard children.isEmpty == false else {
            return nil
        }

        guard Self.matchesDelimiter(scanner, character: character, length: length) else {
            return nil
        }
        guard let lastContentCharacter = scanner.text[contentStartIndex ..< scanner.index].last, lastContentCharacter.isWhitespace == false else {
            return nil
        }

        let contentEnd = scanner.location
        Self.advance(&scanner, by: length)

        if character == "_", Self.hasValidUnderscoreCloserPostChar(scanner) == false {
            return nil
        }

        return MarkdownEmphasis(
            marker: marker,
            children: children,
            contentSpan: SourceSpan(start: contentStart, end: contentEnd),
            span: SourceSpan(start: start, end: scanner.location)
        )
    }

    /// Assumes the scanner is positioned at a backtick. Content is never
    /// re-parsed as inline nodes and no leading/trailing space is stripped —
    /// consistent with the simplified approach taken for emphasis, rather
    /// than CommonMark's conditional stripping rule. Returns `nil` under the
    /// same no-observable-state-change contract as `parseLink`.
    private static func parseCodeSpan(_ scanner: inout SourceScanner) -> MarkdownCodeSpan? {
        let start = scanner.location
        let fenceLength = scanner.advance(while: { $0 == "`" }).count
        let contentStartIndex = scanner.index
        let contentStart = scanner.location

        while scanner.isAtEnd == false {
            guard scanner.current == "`" else {
                scanner.advance()
                continue
            }
            let closingCheckpoint = scanner
            let closingLength = scanner.advance(while: { $0 == "`" }).count
            guard closingLength == fenceLength else {
                // A run of the wrong length isn't our closer — it's just
                // more content, e.g. the middle "``" in "`a``b`".
                continue
            }
            let text = String(scanner.text[contentStartIndex ..< closingCheckpoint.index])
            return MarkdownCodeSpan(
                text: text,
                contentSpan: SourceSpan(start: contentStart, end: closingCheckpoint.location),
                span: SourceSpan(start: start, end: scanner.location)
            )
        }

        return nil
    }
}
