import Foundation
import SquidCore
import SquidMarkdown
import SquidOrg

/// Converts source-specific syntax trees into Squid's normalized semantic model.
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
        // Attached affiliated keywords sit directly above their element, so a pending
        // `#+NAME:` always belongs to the next block produced.
        var pendingName: String?
        for node in syntaxTree.nodes {
            if let name = Self.attachedName(node) {
                pendingName = name
            }
            guard let (block, nodeDiagnostics) = self.normalizeOrgNode(node) else {
                continue
            }
            blocks.append(self.named(block, pendingName))
            pendingName = nil
            diagnostics.append(contentsOf: nodeDiagnostics)
        }
        return NormalizationResult(document: Document(id: header.id, metadata: header.metadata, blocks: blocks), diagnostics: diagnostics)
    }

    public func normalize(markdown syntaxTree: MarkdownSyntaxTree) -> NormalizationResult {
        let header = self.markdownDocumentHeader(syntaxTree.nodes)
        var diagnostics = syntaxTree.diagnostics + header.diagnostics
        var blocks: [Block] = []
        for node in syntaxTree.nodes {
            guard let (block, nodeDiagnostics) = self.normalizeMarkdownNode(node) else {
                continue
            }
            blocks.append(block)
            diagnostics.append(contentsOf: nodeDiagnostics)
        }
        return NormalizationResult(document: Document(id: header.id, metadata: header.metadata, blocks: blocks), diagnostics: diagnostics)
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
}
