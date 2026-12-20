import IntertextCore
import IntertextOrg

/// Transclusion options, shared by both formats.
///
/// org writes them as org-transclusion keywords: `:only-contents`, `:lines 3-5`, and Intertext's
/// `:intertext-display inline|block-quote|excerpt N|full`; other `:key value…` options belong to
/// org-transclusion and are skipped. Markdown writes the same words without colons and the
/// display mode bare: `only-contents`, `lines 3-5`, `excerpt 200`.
extension Normalizer {
    /// The display mode, selection, and the tokens Intertext didn't understand.
    typealias TransclusionOptions = (displayMode: TransclusionDisplayMode?, selection: TransclusionSelection, unsupported: [String])

    func orgTransclusion(_ node: OrgTransclusion) -> (Block, BlockOrigin, [Diagnostic]) {
        guard let link = node.link else {
            let warning = Diagnostic(severity: .warning, message: "#+TRANSCLUDE: needs a link at the start of its value", span: node.span)
            let origin = BlockOrigin(span: node.span, text: Self.verbatimOrigins(node.text, at: node.span.start.utf8Offset))
            return (.raw(RawBlock(format: .org, text: node.text, span: node.span)), origin, [warning])
        }
        let options = Self.transclusionOptions(node.options, keyPrefix: ":", displayKey: ":intertext-display")
        let block = TransclusionBlock(link: self.normalizedOrgLink(link), displayMode: options.displayMode, selection: options.selection, span: node.span)
        let origin = BlockOrigin(span: node.span, inlines: Self.orgInlineOrigins(link.label))
        return (.transclusion(block), origin, Self.unsupportedOptionDiagnostics(options.unsupported, span: node.optionsSpan))
    }

    static func unsupportedOptionDiagnostics(_ tokens: [String], span: SourceSpan?) -> [Diagnostic] {
        return tokens.map { Diagnostic(severity: .warning, message: "unsupported transclusion option '\($0)'", span: span) }
    }

    /// Parses option tokens. With a `displayKey`, the display mode follows that key; without
    /// one, display words stand alone. Keys starting with `keyPrefix` that Intertext doesn't know
    /// are skipped together with their values.
    static func transclusionOptions(_ text: String, keyPrefix: String, displayKey: String?) -> TransclusionOptions {
        let tokens = text.split(separator: " ").map(String.init)
        var options: TransclusionOptions = (nil, TransclusionSelection(), [])
        var index = 0
        while index < tokens.count {
            let token = tokens[index]
            index += 1
            if token == keyPrefix + "only-contents" {
                options.selection.omitsHeadingLine = true
                continue
            }
            if token == keyPrefix + "lines" {
                if let lines = Self.lineRange(index < tokens.count ? tokens[index] : "") {
                    options.selection.lines = lines
                    index += 1
                }
                else {
                    options.unsupported.append(token)
                }
                continue
            }
            if token == displayKey {
                let next = Self.parseDisplayMode(tokens, from: index, into: &options)
                if next == index {
                    options.unsupported.append(token)
                }
                index = next
                continue
            }
            if displayKey == nil {
                let next = Self.parseDisplayMode(tokens, from: index - 1, into: &options)
                if next != index - 1 {
                    index = next
                    continue
                }
            }
            if keyPrefix.isEmpty == false, token.hasPrefix(keyPrefix) == true {
                // Another org-transclusion option: skip its value words.
                while index < tokens.count, tokens[index].hasPrefix(keyPrefix) == false {
                    index += 1
                }
                continue
            }
            options.unsupported.append(token)
        }
        return options
    }

    /// Reads a display mode at `index`; returns the index after it, or `index` unchanged (with
    /// nothing recorded) when the words there aren't a display mode.
    private static func parseDisplayMode(_ tokens: [String], from index: Int, into options: inout TransclusionOptions) -> Int {
        guard index < tokens.count else {
            return index
        }
        switch tokens[index] {
            case "inline":
                options.displayMode = .inline
            case "block-quote":
                options.displayMode = .blockQuote
            case "full":
                options.displayMode = .full
            case "excerpt":
                if index + 1 < tokens.count, let length = Int(tokens[index + 1]), length > 0 {
                    options.displayMode = .excerpt(maxLength: length)
                    return index + 2
                }
                options.displayMode = .excerpt(maxLength: nil)
            default:
                return index
        }
        return index + 1
    }

    /// `"3-5"` as `3 ... 5`; `nil` unless both bounds are positive and ordered.
    private static func lineRange(_ token: String) -> ClosedRange<Int>? {
        let bounds = token.split(separator: "-", omittingEmptySubsequences: false)
        guard bounds.count == 2, let lower = Int(bounds[0]), let upper = Int(bounds[1]), lower >= 1, lower <= upper else {
            return nil
        }
        return lower ... upper
    }
}
