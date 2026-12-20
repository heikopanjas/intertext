import Foundation
import IntertextCore
import IntertextMarkdown
import IntertextOrg

/// Converts source-specific syntax trees into Intertext's normalized semantic model.
///
/// Normalization is total: a construct the model can't represent yet becomes
/// `Block.raw` plus, where the source was genuinely malformed (an
/// unterminated code block), a diagnostic — never a failure. `throws` is not
/// used here, matching `Parser`'s own contract that malformation degrades to
/// diagnostics rather than aborting.
///
/// Metadata and IDs: org `#+KEY:` keywords and the file-level property drawer, and Markdown
/// front matter, fill `Document.metadata` with lowercased keys; the `ID`/`id` entry becomes
/// `Document.id` instead. A present but unusable ID produces an error diagnostic and stays
/// `nil`. Keyword lines, property drawers, front matter, and planning lines never become blocks.
public struct Normalizer: Sendable {
    public init() {}

    public func normalize(org syntaxTree: OrgSyntaxTree) -> NormalizationResult {
        let header = self.orgDocumentHeader(syntaxTree.nodes)
        var diagnostics = syntaxTree.diagnostics + header.diagnostics
        var blocks: [Block] = []
        var origins: [BlockOrigin] = []
        // Attached affiliated keywords sit directly above their element, so a pending
        // `#+NAME:` or `#+ATTR_INTERTEXT: :id` always belongs to the next block produced.
        var pendingName: String?
        var pendingIDs: [(value: String?, span: SourceSpan?)] = []
        for node in syntaxTree.nodes {
            if let keyword = Self.attachedKeyword(node) {
                if keyword.key.uppercased() == "NAME" {
                    pendingName = keyword.value
                }
                if keyword.key.uppercased() == "ATTR_INTERTEXT" {
                    if let candidate = Self.intertextIDCandidate(keyword) {
                        pendingIDs.append(candidate)
                    }
                }
            }
            guard let (block, origin, nodeDiagnostics) = self.normalizeOrgNode(node) else {
                continue
            }
            origins.append(origin)
            let identity = self.validatedID(pendingIDs, carrier: "#+ATTR_INTERTEXT :id")
            blocks.append(self.annotated(block, name: pendingName, id: identity.id))
            pendingName = nil
            pendingIDs = []
            diagnostics.append(contentsOf: nodeDiagnostics + identity.diagnostics)
        }
        return NormalizationResult(document: Document(id: header.id, metadata: header.metadata, blocks: blocks), diagnostics: diagnostics, origins: origins)
    }

    public func normalize(markdown syntaxTree: MarkdownSyntaxTree) -> NormalizationResult {
        let header = self.markdownDocumentHeader(syntaxTree.nodes)
        var diagnostics = syntaxTree.diagnostics + header.diagnostics
        var blocks: [Block] = []
        var origins: [BlockOrigin] = []
        // An ID line gives its ID to the block directly below it; anything else in between
        // leaves the ID unattached.
        var pendingIDs: IDCandidates = []
        for node in syntaxTree.nodes {
            guard let (block, origin, nodeDiagnostics) = self.normalizeMarkdownNode(node, idCandidates: pendingIDs) else {
                if case .idLine(let line) = node {
                    pendingIDs.append((line.comment.id, line.comment.idSpan))
                    continue
                }
                diagnostics.append(contentsOf: Self.danglingIDDiagnostics(pendingIDs))
                pendingIDs = []
                continue
            }
            pendingIDs = []
            blocks.append(block)
            origins.append(origin)
            diagnostics.append(contentsOf: nodeDiagnostics)
        }
        diagnostics.append(contentsOf: Self.danglingIDDiagnostics(pendingIDs))
        return NormalizationResult(document: Document(id: header.id, metadata: header.metadata, blocks: blocks), diagnostics: diagnostics, origins: origins)
    }

    /// `nil` unless `raw` parses to a URL with an explicit scheme — `URL(string:)`
    /// alone accepts junk like `"*Heading"` as a relative reference. Path/`id:`/
    /// section resolution belongs to the future document index, not here.
    func resolveURL(_ raw: String) -> URL? {
        guard let url = URL(string: raw), url.scheme != nil else {
            return nil
        }
        return url
    }

    /// The usable ID among `candidates`, the values one carrier offers for one ID, such as
    /// every `:ID:` property of one drawer. Repeated or unusable IDs yield `nil` and an error.
    /// - Parameters:
    ///   - candidates: Each candidate's value (`nil` when it isn't a plain value) and span.
    ///   - carrier: How the diagnostic names the carrier, e.g. "heading :ID: property".
    /// - Returns: The ID, or `nil` and the diagnostic explaining why it can't be used.
    func validatedID(_ candidates: [(value: String?, span: SourceSpan?)], carrier: String) -> (id: String?, diagnostics: [Diagnostic]) {
        guard let first = candidates.first else {
            return (nil, [])
        }
        guard candidates.count == 1 else {
            return (nil, [Diagnostic(severity: .error, message: "repeated \(carrier); the ID is ignored until only one remains", span: candidates[1].span)])
        }
        guard let value = first.value else {
            return (nil, [Diagnostic(severity: .error, message: "\(carrier) isn't a plain value; the ID is ignored", span: first.span)])
        }
        guard StableIdentifier.isValid(value) == true else {
            let message = "invalid ID '\(value)' in \(carrier): an ID can't be empty or contain whitespace, control characters, [, ], <, or >"
            return (nil, [Diagnostic(severity: .error, message: message, span: first.span)])
        }
        return (value, [])
    }

    /// Rewrites `\r\n`/`\r` to `\n` throughout `text`, applied to both prose
    /// and code block text so `Document` equality is line-ending independent.
    /// The syntax tree stays byte-exact; only the semantic model normalizes.
    func normalizeLineEndings(_ text: String) -> String {
        // `text.contains("\r")` would miss this: "\r\n" is a single Swift
        // Character (grapheme cluster), so Character-level substring search
        // never matches a bare "\r" against it. Check UTF-8 bytes instead.
        guard text.utf8.contains(0x0D) == true else {
            return text
        }
        var result = ""
        for line in SourceLine.split(text) {
            result += line.text
            result += line.terminator.isEmpty == true ? "" : "\n"
        }
        return result
    }

    /// Prose `text` with LF line endings and without the spaces and tabs that start its
    /// lines, so wrapped and indented paragraph lines don't keep their indentation. The
    /// first line keeps them unless `startsLine`: text after another inline continues a line.
    func normalizeProse(_ text: String, startsLine: Bool) -> String {
        let indented = startsLine == true && (text.first == " " || text.first == "\t")
        if indented == false, text.utf8.contains(where: { $0 == 0x0A || $0 == 0x0D }) == false {
            return text
        }
        var result = ""
        for (index, line) in SourceLine.split(text).enumerated() {
            result += line.text.dropFirst(Self.proseIndentation(line, index: index, startsLine: startsLine))
            result += line.terminator.isEmpty == true ? "" : "\n"
        }
        return result
    }

    /// `parts` trimmed of spaces and tabs, without empty ones and repeats, in their order.
    static func tags(_ parts: [Substring]) -> [String] {
        var tags: [String] = []
        for part in parts {
            let tag = String(part.drop(while: Self.isTagSpace).reversed().drop(while: Self.isTagSpace).reversed())
            if tag.isEmpty == false, tags.contains(tag) == false {
                tags.append(tag)
            }
        }
        return tags
    }

    private static func isTagSpace(_ character: Character) -> Bool {
        return character == " " || character == "\t"
    }
}
