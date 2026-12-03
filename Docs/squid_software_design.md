# Squid Software Design

**Structured document engine for org-mode and Markdown**

**Planned extension: verbatim general text and source code with optional LSP analysis**

*Author: Heiko*

---

## Overview

Squid is a Swift 6 structured-document engine for transforming org-mode and Markdown documents into internal representations that can power a highly customizable editor.

The planned extension brings general text and standalone source code into the same document-processing architecture. General text remains verbatim; source code gains optional language analysis through the Language Server Protocol (LSP). These capabilities are design targets and are not yet implemented. The extension concerns the reusable engine; a native editing surface remains separate work.

Squid is intended to provide the shared document and editing foundation for terminal and graphical editors. Both frontends should use the same source storage, editing operations, and analysis while maintaining their own input handling and layout. The staged delivery plan is in [Shared Editor Implementation Plan](#shared-editor-implementation-plan).

Squid is not merely a Markdown editor, an org-mode clone, or a graph-note application. Its central purpose is to provide a document engine with:

- loss-preserving parsing
- normalized document semantics
- precise typography
- rich font and spacing control
- cross-document linking
- referenceable fragments
- transclusion
- future editor integration

The guiding separation is:

```text
source syntax ≠ document meaning ≠ visual appearance
```

A heading in the source document should not imply a fixed font, size, weight, or spacing. The document model should describe that something is a heading; the style and layout layers decide how it is rendered.

## Core Architecture

The org-mode and Markdown processing pipeline is:

```text
Source text
  ↓
Format-specific parser
  ↓
Loss-preserving syntax tree
  ↓
Normalized semantic document model
  ↓
Style / typography engine
  ↓
Editor / renderer
```

The major layers are:

- Parser
- Syntax AST
- Semantic AST
- Style engine
- Document index
- Reference graph
- Editor model
- Renderer

Squid should remain format-aware without being format-bound. org-mode and Markdown are input/source formats, but the editor should operate on Squid's internal document model.

The planned shared architecture retains an authoritative source document before deriving format-specific representations:

```text
Source document: exact text, format/language identity, URI, revision
  ├─ Org / Markdown → loss-preserving syntax tree → normalized Document
  ├─ General text   → verbatim content           → normalized Document
  └─ Source code    → whole-file code content    → normalized Document
                   → optional language server  → source-range annotations

Document + available annotations → style engine → editor / renderer
```

Language-server results enrich the document asynchronously. They do not replace the source text or require every supported language to produce a local syntax tree. Content remains usable when analysis is unavailable.

## Swift Package Layout

A possible Swift package structure:

```text
Squid/
  Sources/
    SquidCore/
      Document.swift
      Block.swift
      Inline.swift
      SourceSpan.swift

    SquidOrg/
      OrgParser.swift
      OrgSyntax.swift

    SquidMarkdown/
      MarkdownParser.swift
      MarkdownSyntax.swift

    SquidNormalize/
      Normalizer.swift

    SquidStyle/
      StyleRule.swift
      TextStyle.swift
      BlockStyle.swift

    SquidIndex/
      DocumentIndex.swift
      DocumentLink.swift
      LinkTarget.swift
      HeadingID.swift
      FragmentID.swift

    SquidReferences/
      Transclusion.swift

    SquidEditor/
      EditorModel.swift
```

This keeps parsing, semantics, typography, indexing, references, and editor behavior separate.

The extension proposes an optional `SquidLSP` module for language-server communication and lifecycle management. It consumes shared source and analysis models from `SquidCore`; the core must remain independent of LSP transport, server processes, and language-specific tooling. This module is not yet declared in `Package.swift`. The existing parser, normalization, style, index, reference, and editor boundaries remain in place.

## Two-Layer AST Design

Squid should keep source representation separate from normalized meaning. Org-mode and Markdown use the two AST layers below. General text and source code share the source-document foundation without requiring a format-specific syntax tree.

### Shared source document (planned)

A source document owns exact source text, format identity, optional programming-language identity, document URI, and revision. It is the authority for source extraction, analysis requests, and future rewriting. Existing syntax trees should be associated with the source revision they describe.

Preserve tabs, blank lines, trailing spaces, and original line terminators. The semantic model is a derived projection: existing org-mode and Markdown normalization changes line endings and drops blank-line trivia, so it cannot reconstruct the original source. Language servers must receive the original source rather than normalized text. This design operates on decoded text; file encoding and binary-file support are outside this extension.

### Loss-preserving syntax tree

The first layer is format-specific and should preserve the original source as much as practical.

Examples:

```text
OrgSyntaxTree
MarkdownSyntaxTree
```

This layer should keep:

- exact source ranges
- raw text
- whitespace and trivia where relevant
- comments
- org drawers
- Markdown fence info strings
- heading markers
- metadata syntax
- source-specific constructs

This layer is necessary for round-tripping, diagnostics, editor features, and safe rewriting.

### Normalized semantic AST

The second layer is Squid's normalized document model.

Example:

```swift
public struct Document: Sendable, Equatable {
    public var metadata: Metadata
    public var blocks: [Block]
}
```

Core block model:

```swift
public enum Block: Sendable, Equatable {
    case heading(Heading)
    case paragraph([Inline])
    case list(ListBlock)
    case codeBlock(CodeBlock)
    case quote([Block])
    case table(Table)
    case thematicBreak
    case raw(RawBlock)
}
```

Inline model:

```swift
public enum Inline: Sendable, Equatable {
    case text(String)
    case emphasis([Inline])
    case strong([Inline])
    case code(String)
    case link(Link)
    case image(Image)
    case lineBreak
    case raw(RawInline)
}
```

The semantic AST should be suitable for analysis, rendering, indexing, and editor operations.

### Verbatim content and analysis annotations (planned)

General text needs an explicit verbatim content representation that retains whitespace and line layout. Do not infer headings, links, lists, emphasis, or prose paragraphs from it. Keep its content exact rather than applying the existing prose normalization rules.

Standalone source code can initially project into one `CodeBlock` containing the complete file and language identity. Preserve its whitespace and keep the original source document available regardless of any normalization used for presentation. This reuses the existing code-content model without inventing a universal programming-language AST.

Represent document symbols, token classifications, and analysis diagnostics as optional annotations over source ranges, associated with a source revision. Symbols may form an outline and expose declaration regions; functions and classes do not need to become prose blocks. LSP document symbols and semantic tokens are selected analysis results, not a complete loss-preserving syntax tree. A local parser may be added later where complete syntax or offline analysis is required.

## Source Locations

Use explicit, serializable source locations instead of relying only on `String.Index`.

```swift
public struct SourceLocation: Sendable, Equatable {
    public let utf8Offset: Int
    public let line: Int
    public let column: Int
}

public struct SourceSpan: Sendable, Equatable {
    public let start: SourceLocation
    public let end: SourceLocation
}
```

This helps with:

- diagnostics
- testing
- indexing
- editor selections
- persistence
- debugging
- source-to-AST mapping

### External position mapping (planned)

Squid's scanner currently uses UTF-8 byte offsets, one-based lines, and one-based grapheme-cluster columns. LSP positions use zero-based lines and offsets in a negotiated encoding, with UTF-16 as the default. These columns cannot be copied directly into `SourceLocation`. See the [LSP position specification](https://github.com/microsoft/language-server-protocol/blob/gh-pages/_specifications/lsp/3.18/types/position.md).

A reusable position map must convert between external positions and canonical source byte ranges for the exact source revision. Handle UTF-8 and UTF-16, emoji, combining characters, CRLF/CR/LF, and end-of-file positions. External ranges can end inside a grapheme cluster; preserve their byte boundaries rather than silently rounding them to Swift `Character` boundaries. Adapters must account for the current source-slicing helpers' character-boundary restriction.

Build the line index once per source snapshot and reuse it across analysis results. Avoid rescanning the entire file separately for each symbol, token, or diagnostic.

## Swift 6 Design Choices

Squid should use mostly value types:

- `struct`
- `enum`
- `Sendable`
- `Equatable`

Public AST nodes should behave predictably and preferably be immutable or value-semantic.

Prefer enums over protocol-heavy node hierarchies:

```swift
public enum Block: Sendable, Equatable {
    case heading(Heading)
    case paragraph(Paragraph)
}
```

Avoid unnecessary existential node protocols such as:

```swift
protocol BlockNode {}
```

unless there is a clear need.

Parser internals may use mutable state, but the produced AST should be safe to pass around, compare, cache, and analyze.

## Parser Architecture

Start with hand-written parsers rather than parser combinators.

Reasons:

- org-mode is irregular
- recursive document structures are easier to debug manually
- Swift parser combinators can become allocation-heavy
- complex generic parser combinators may hurt compile times
- diagnostics are easier to control in handwritten parsers

A parser protocol could be:

```swift
public protocol Parser {
    associatedtype Output

    func parse(_ source: String) throws -> Output
}
```

Concrete parsers can use mutable scanner types internally.

### Optional LSP analysis (planned)

Keep the handwritten org-mode and Markdown parsers. Programming-language analysis can be delegated to external language servers through `SquidLSP`, avoiding a separate parser implementation for every language. LSP standardizes language-service requests and responses; it does not standardize full syntax-tree export. See the [LSP overview](https://microsoft.github.io/language-server-protocol/) and [protocol specification](https://github.com/Microsoft/language-server-protocol/blob/gh-pages/_specifications/lsp/3.17/specification.md).

The initial integration covers:

- JSON-RPC transport, initialization, capability negotiation, and shutdown
- caller-provided server executable, workspace root, and configuration
- document open/change/close synchronization, supporting full or incremental updates according to server capabilities
- document symbols for outlines, semantic tokens for classification, and diagnostics
- asynchronous requests, cancellation, and server-failure handling

Request only supported features. Accept hierarchical `DocumentSymbol` results or flat `SymbolInformation` results without inferring a hierarchy from the latter's ranges or container names. Token classifications are optional and need not cover every source character. See the [document symbols specification](https://github.com/microsoft/language-server-protocol/blob/gh-pages/_specifications/lsp/3.18/language/documentSymbol.md) and [semantic tokens specification](https://github.com/microsoft/language-server-protocol/blob/gh-pages/_specifications/lsp/3.18/language/semanticTokens.md).

Server startup, unavailable capabilities, malformed source, and analysis failure must not prevent access to preserved text. Completion, formatting, refactoring, and a native editing surface are outside the initial analysis scope.

### Analysis revisions (planned)

Associate analysis with the document URI and source revision it describes. Capture the revision when dispatching a request and prevent a late response for an older revision from replacing current annotations. Use diagnostic versions when supplied by the server; unversioned notifications require lifecycle-aware handling rather than an assumption that they describe the latest snapshot.

Source replacement invalidates affected analysis and position maps. Preserve the source independently of analysis caches, and expose unavailable or stale analysis explicitly. Restarting a server requires synchronizing the current source again before accepting fresh analysis.

## org-mode Scope

org-mode is the harder input format.

Important org-specific constructs include:

- headings
- TODO keywords
- tags
- planning lines
- property drawers
- drawers
- source/code blocks
- metadata keywords
- links
- tables
- timestamps
- clock entries
- Babel-related blocks

Do not implement all of org-mode at once.

**Initial subset:**

- headings
- paragraphs
- lists
- code blocks
- metadata
- links
- property drawers

**Later subset:**

- tables
- timestamps
- clock entries
- macros
- LaTeX fragments
- Babel execution metadata
- dynamic blocks

## Markdown Scope

Markdown support should normalize into the same semantic AST where possible, while preserving Markdown-specific source details in the syntax tree.

Important Markdown constructs:

- ATX headings
- Setext headings
- paragraphs
- emphasis
- strong emphasis
- inline code
- fenced code blocks
- indented code blocks
- block quotes
- lists
- links
- images
- thematic breaks
- tables, if a table extension is supported
- YAML front matter, required because it holds the document ID (see below)
- HTML comments, as far as they carry Squid IDs and transclusion markers (`<!-- id: … -->`, `<!-- transclude … -->`); other HTML stays raw

Front matter is a `---` delimited block at the very start of the file. Squid parses a flat YAML subset with a hand-written parser and no dependency: top-level `key: value` pairs whose values are plain or quoted scalars. These fill `Document.metadata`, whose `[String: String]` fields match that shape. Anything else, such as nested maps, lists, or anchors, stays byte-exact in the syntax tree, is left out of `metadata`, and gets an info diagnostic. Full YAML would need a third-party library and a C dependency, which the format parsers avoid.

Markdown extensions should be modeled explicitly rather than hidden inside generic raw strings whenever they are important to editor behavior.

## Typography and Style Engine

Typography is a first-class concern.

The semantic document model must not hardcode visual choices. Styling should be user data, not application policy.

Example text style:

```swift
public struct TextStyle: Sendable, Equatable {
    public var fontFamily: String
    public var fontSize: Double
    public var fontWeight: FontWeight
    public var lineHeight: LineHeight
    public var tracking: Double
    public var paragraphSpacingBefore: Double
    public var paragraphSpacingAfter: Double
}
```

Example selectors:

```swift
public enum StyleSelector: Sendable, Hashable {
    case document
    case paragraph
    case heading(level: Int)
    case codeBlock
    case inlineCode
    case quote
    case list(depth: Int)
    case orgTodoKeyword(String)
    case orgPropertyDrawer
    case transclusion(TransclusionTargetKind)
}

public enum TransclusionTargetKind: Sendable, Hashable {
    case document
    case section
    case fragment
}
```

`.quote` selects block quotes. `.transclusion` selects the frame around transcluded content, by what the transclusion targets; heading anchors count as `.section`. A rule for it can set the display mode through `BlockStyle.transclusionDisplay: TransclusionDisplayMode?`, along with the frame's indent, border, and citation. A display mode written in the source overrides the rule. With no rule and no override, the display mode is `.full`. The transcluded content itself is styled by the showing document's normal rules; there are no "inside a transclusion" selectors.

Example style rule:

```swift
public struct StyleRule: Sendable, Equatable {
    public var selector: StyleSelector
    public var textStyle: TextStyle
    public var blockStyle: BlockStyle
}
```

The core principle:

```text
Same document. Different presentations. No document rewrite required.
```

For the planned extension, verbatim text receives user-controlled typography and source-code token classifications can select theme rules. Language servers describe token roles; they must not decide fonts, colors, weight, or spacing. Analysis changes presentation annotations without rewriting source content.

## Rendering Direction

Avoid making this the main architecture:

```text
AST → HTML → WebView → CSS
```

That route can be flexible, but it risks losing precise native editor control.

The planned frontend boundary is:

```text
Terminal input adapter ─┐
                       ├─ Shared commands → editing session → source changes
Graphical input adapter┘                              ↓
                                      parsing / normalization / analysis
                                                     ↓
                                      presentation with source mappings
                                           ├─ Terminal layout / renderer
                                           └─ Graphical layout / renderer
```

Share document meaning, editing behavior, source mappings, and style resolution. Each frontend owns viewport geometry, wrapping, hit testing, and conversion between display coordinates and logical positions. A terminal display cell, a graphical glyph position, and a source column are different coordinates. Terminal widths need explicit treatment of tabs, combining characters, wide characters, emoji, and terminal capabilities; Unicode's width property alone is insufficient. See [Unicode terminal-width guidance](https://www.unicode.org/reports/tr11/).

Keep key bindings, escape-sequence decoding, native input composition, clipboard access, mouse events, and accessibility in frontend adapters. Input adapters translate interactions into shared editing commands; rendering adapters consume immutable presentation snapshots and map display locations back to source positions. Fonts and precise spacing remain available to graphical themes; terminal themes select supported attributes and cell-based layout without rewriting content.

The macOS graphical backend can use:

```text
Squid AST
  ↓
Style engine
  ↓
AttributedString / NSAttributedString
  ↓
TextKit 2 or custom layout
```

This keeps control over:

- fonts
- line height
- paragraph spacing
- selection
- editing behavior
- native input handling
- layout precision

## Cross-Document Links

Squid should support links between documents, without imposing org-roam, zettelkasten, daily notes, or graph-first workflows.

The requirement is:

```text
Documents can link to other documents.
Squid understands those links structurally.
```

This enables:

- opening linked documents
- showing backlinks
- detecting broken links
- renaming or moving documents safely

Everything in this section is planned. The current `SquidIndex` types are plain data, and nothing yet turns a parsed `Link` into a `DocumentLink`. The model below replaces the current `LinkTarget` and `SquidReferences/ReferenceTarget.swift` when it is implemented.

### Document identity

A document's identity is a stable ID stored in the document itself. Rename and move change a document's path but not its ID. The index uses paths only to look up IDs.

org keeps the ID in a file-level property drawer before the first heading. org-id and org-roam use the same place, so org's own `id:` links keep working:

```org
:PROPERTIES:
:ID: 3f2a9c1e-7b4d-4e8a-9f0c-2d6b1a5e8c47
:END:
#+TITLE: Design Notes
```

Markdown keeps it in YAML front matter (see [Markdown Scope](#markdown-scope) for the supported subset):

```markdown
---
id: 3f2a9c1e-7b4d-4e8a-9f0c-2d6b1a5e8c47
---
# Design Notes
```

Both need property drawer and front matter parsing, which is not yet implemented.

Any non-empty string is a valid ID. Squid generates new IDs as UUIDs.

When the index finds a document without an ID, it generates one and emits an edit that inserts it into that document. The host applies the edit without asking the user. Squid never writes files itself; load and save belong to the host (see Milestone 7). Until the host applies the edit, the index uses the generated ID.

Two documents with the same ID, usually after a file was copied, each get a warning diagnostic, and `id:` links to that ID resolve as `ambiguousID`. Squid reassigns neither ID, because it can't tell which file is the copy.

### Heading identity

Documents and headings share one ID namespace, as in org-id and org-roam. Fragments join the same namespace (see [Referenceable Fragments](#referenceable-fragments-and-transclusion)). An `id:` link names a document, a heading, or a fragment, and the index decides which. The duplicate rule covers the whole namespace: two headings, or a heading and a document, with the same ID get warnings and resolve as `ambiguousID`.

org keeps a heading's ID in the property drawer directly under the heading line, or under its planning line (`SCHEDULED:`, `DEADLINE:`) when it has one, as org requires. Position tells it apart from the file-level drawer, which comes before the first heading:

```org
* Typography
:PROPERTIES:
:ID: 8c47e1d2-5a3b-4f6e-9d0c-7b2a1e4f3c58
:END:
```

Markdown keeps it in an HTML comment at the end of the heading line:

```markdown
## Typography <!-- id: 8c47e1d2-5a3b-4f6e-9d0c-7b2a1e4f3c58 -->
```

GitHub, pandoc, and other CommonMark renderers treat the comment as raw HTML and don't display it. It sits on the heading's own line, so it moves with the heading when someone cuts and pastes or refiles it, and it works for ATX and setext headings. Pandoc attributes like `{#intro}` stay anchors. They are short local names by convention, and as global IDs, `{#intro}` in ten files would collide. A pandoc attribute with a custom key was rejected because GitHub and plain CommonMark show it as heading text.

The Markdown heading parser recognizes the comment only at the end of a heading line, and the syntax tree keeps it byte-exact. `Normalizer` removes it from the title and stores the ID in a new `Heading.id: String?` field. org's heading drawer fills the same field, so nothing after normalization depends on the source format. Slugs for `#` anchors come from the title without the comment, so adding an ID never changes a heading's anchor. GitHub's own anchor generation is believed to ignore the comment too; verify before relying on it.

Unlike document IDs, heading IDs are assigned on demand. Squid adds one only when someone creates a link to that heading through Squid, the way org's `org-id-get-create` does when storing a link. Giving every heading an ID would put a drawer or comment under every heading in every file. The new ID is a UUID, inserted by the same edit that creates the link.

A heading keeps its ID when it moves to another document, and `id:` links follow it: the index re-resolves them to the heading's new document. A heading without an ID can still be linked by anchor. Anchor links name a heading by title or slug, so renaming the heading breaks them, and they show up in the broken-link report. That is intended, since an anchor is a name, not an identity.

Both formats need heading-level parsing, which is not yet implemented: org property drawers under headings, and the Markdown heading comment.

### Workspace roots

The caller supplies one or more named roots:

```swift
public struct WorkspaceRoot: Sendable, Hashable {
    public var name: String
    public var location: URL
}
```

The index maps a root plus a root-relative path to a `DocumentID`. The ID itself has no root component.

### Link syntax and resolution

These destinations are document links:

| Form | org | Markdown |
|---|---|---|
| Path | `[[./design.org]]`, `[[file:design.org][Design]]` | `[Design](design.md)` |
| ID | `[[id:3f2a9c1e-…][Design]]` | `[Design](id:3f2a9c1e-…)` |

Resolution checks for `id:` and `file:` before the normalizer's rule that fills `Link.destination` for any destination with a URL scheme. Otherwise `id:` would become an external URL. Other schemes, such as `https:`, resolve to `.url`. Markdown paths are percent-decoded before lookup.

Path rules:

- a relative path resolves against the linking document's directory
- a leading `/` means the top of the linking document's root
- the extension must be written; Squid does not try `.org` or `.md`
- a path resolves only inside the linking document's root; one that leaves the root is unresolved with reason `outsideRoot`

`id:` links resolve across all roots. They are the only way to link into another root. There is no root-qualified path syntax, because other org and Markdown tools would not understand it.

An org link without a type counts as a path only when it starts with `/`, `./`, or `../`, as in org itself. Otherwise org treats `[[design.org]]` as a search inside the current document, and so does Squid (see the anchor rules below).

Anchors select a heading or a named block inside the target document:

- Markdown `design.md#typography` matches a heading's GitHub-style slug; as on GitHub, later headings with the same slug get `-1`, `-2`, and so on, in document order
- org `[[file:design.org::*Typography]]` matches a heading title exactly
- org `[[file:design.org::#typography]]` matches a heading's `CUSTOM_ID` property
- org `[[file:design.org::style-rules]]` matches a block's `#+NAME:` keyword

An anchor without a path searches the linking document itself: Markdown `[Rules](#typography)`, and org `[[*Typography]]`, `[[#typography]]`, or `[[style-rules]]`. org's `#+NAME:` is a local, human-chosen label, often also used by Babel to refer to tables and source blocks. It is separate from the global fragment ID (see [Fragment ID syntax](#fragment-id-syntax)), and a block can have both.

When several headings or blocks match, the first in document order wins, as in org. If the document resolves but nothing matches the anchor, the link is unresolved with reason `anchorNotFound`; Squid doesn't fall back to org's plain-text search. A matching anchor resolves to `.anchor(document, name)`. Like heading titles, a renamed `#+NAME:` breaks the anchor links that use it. An `id:` link that names a heading resolves to `.section(document, HeadingID)` (see [Heading identity](#heading-identity)).

### Link model

```swift
public struct DocumentID: Sendable, Hashable {
    public let rawValue: String
}

/// A heading's stable in-file ID. Headings reached only by anchor have none.
public struct HeadingID: Sendable, Hashable {
    public let rawValue: String
}

public struct DocumentLink: Sendable, Equatable {
    public var source: DocumentID
    public var target: LinkTarget
    public var kind: LinkKind
    public var label: String?
    public var span: SourceSpan?
}

public enum LinkKind: Sendable, Equatable {
    case link
    case transclusion
}

public enum LinkTarget: Sendable, Equatable {
    case document(DocumentID)
    /// A heading with a stable ID; the document is where it currently lives.
    case section(DocumentID, HeadingID)
    /// A heading named by slug, title, or CUSTOM_ID, or an org block named by #+NAME.
    case anchor(DocumentID, String)
    case fragment(DocumentID, FragmentID)
    case url(URL)
    case unresolved(raw: String, reason: UnresolvedReason)
}

public enum UnresolvedReason: Sendable, Equatable {
    case notFound
    case ambiguousID
    case anchorNotFound
    case outsideRoot
}
```

Links and transclusions share this one target type. It lives in `SquidIndex`, and `HeadingID` and `FragmentID` move there from `SquidReferences`. `ReferenceTarget` goes away; `Transclusion` uses `LinkTarget`. The current `path` case goes away too, since a path either resolves to a document or ends up unresolved. `FragmentID` stays reserved for regions that aren't headings, such as paragraphs, list items, and code ranges. This breaks the public API, which is acceptable before 1.0 and needs a MINOR version bump.

### Document index

```swift
public struct DocumentIndex: Sendable {
    public var documentsByID: [DocumentID: DocumentSummary]
    public var linksBySource: [DocumentID: [DocumentLink]]
    public var linksByTarget: [DocumentID: [DocumentLink]]
    public var unresolvedLinksBySource: [DocumentID: [DocumentLink]]
}
```

The index updates one document at a time. An update replaces that document's outgoing links and its path and ID entries, so it costs time proportional to that document's links, not to the workspace. A full rebuild runs the same update for every document.

`linksByTarget` holds resolved links keyed by target document, so backlinks are a single lookup. Backlinks to a heading are the links that carry its `HeadingID`, plus `.anchor` links whose name currently matches it. Unresolved links have no target document, so they live in `unresolvedLinksBySource`, which is also the broken-link report. When a new document or ID appears, the index re-resolves the unresolved links that name its path or ID. It needs a lookup from those names to the links, so it doesn't scan every broken link.

### Rename and move

A rename or move changes a document's path, not its ID, so `id:` links keep working. For path links, Squid computes one edit transaction per affected document, rewriting each link to the new location. Moving a document to another directory also changes what its own relative links resolve against, so those links are part of the same set of edits. The host shows the edits and applies them only after the user confirms. If the user declines, the affected links become unresolved with reason `notFound`.

General text and source files should participate in document identity and indexing through the same shared source-document model. Do not infer document links from arbitrary text or treat programming-language symbol references as Markdown/org links. Richer code navigation can later use additional LSP capabilities and its own normalized relationships.

## Referenceable Fragments and Transclusion

Squid should distinguish:

```text
document structure ≠ reference model ≠ rendered transclusion
```

A paragraph, heading, list item, block quote, table, or code block may be referenceable, but "block" should not become the universal content primitive.

This avoids forcing the editor into a Roam-style nested-block model and preserves typographic integrity.

The key distinction is:

```text
Blocks are layout/document units.
Fragments are addressable semantic regions.
Transclusions are rendered references to those regions.
```

Everything in this section is planned. The current `SquidReferences` types are plain data.

### What a fragment is

A fragment is one whole block: a paragraph, a list, a list item, a code block, a table, or a block quote. Headings are not fragments; they have their own identity (see [Heading identity](#heading-identity)). Ranges smaller than a block, such as a single sentence, are not fragments. Their boundaries move with every edit, and keeping them stable needs the reconciliation policy described below for code.

Fragments use the same ID namespace as documents and headings, so `id:` links and transclusions reach them the same way. The same rules apply as for headings:

- IDs are assigned on demand, when someone creates a link or transclusion to the block through Squid
- the ID moves with the block, also into another document, and `id:` links follow it
- a duplicate ID anywhere in the namespace resolves as `ambiguousID`

### Fragment ID syntax

org keeps a fragment ID in an `#+ATTR_SQUID:` affiliated keyword on the line above the element. Affiliated keywords are standard org syntax: they attach to the next element, and exporters for other backends ignore them. The block's own content stays untouched.

```org
#+ATTR_SQUID: :id 5d1e8a2c-6f3b-4a7d-8e9c-1b2a3c4d5e6f
Typography rules belong to the style engine, not the parser.

#+ATTR_SQUID: :id 9b3f0c7a-2d4e-4f6a-8b1c-3e5d7f9a0b2c
#+BEGIN_SRC swift
let x = 1
#+END_SRC
```

org doesn't allow affiliated keywords on individual list items, so org list items are not addressable on their own. A whole org list is.

An org block can also carry a `#+NAME:` label. That label is a local anchor, reached with `[[file:design.org::style-rules]]` (see [Link syntax and resolution](#link-syntax-and-resolution)); the `:id` is the global identity. A block can have both, and transclusions can use either.

Markdown uses the same `<!-- id: … -->` comment as headings:

- inside a paragraph or list item's text, usually at the end of its last line; it belongs to the innermost paragraph or list item containing it, and moves with that block
- on its own line directly above a block, with no blank line between; this is the form for fenced and indented code, tables, block quotes, and whole lists, whose content can't hold the comment

````markdown
Typography rules belong to the style engine. <!-- id: 5d1e8a2c-6f3b-4a7d-8e9c-1b2a3c4d5e6f -->

- first point
- second point <!-- id: 7a2b9c1d-3e4f-4a5b-8c6d-7e8f9a0b1c2d -->

<!-- id: 9b3f0c7a-2d4e-4f6a-8b1c-3e5d7f9a0b2c -->
```swift
let x = 1
```
````

The parsers keep the keyword and comments byte-exact in the syntax tree. `Normalizer` removes them from the content and stores the ID in an `id: String?` field on each addressable block type, the same way `Heading.id` works.

Obsidian's `^id` block marker was rejected. Every renderer other than Obsidian shows it as text, and Obsidian expects short file-local tokens, not global UUIDs.

### Transclusion syntax

org uses the `#+TRANSCLUDE:` keyword of the org-transclusion package, which does the same job in Emacs. Squid files then work in org-transclusion setups, and org-transclusion files work in Squid. Other org tools ignore the keyword line.

```org
#+TRANSCLUDE: [[id:5d1e8a2c-6f3b-4a7d-8e9c-1b2a3c4d5e6f][Typography rule]]
#+TRANSCLUDE: [[file:design.org::*Typography]] :only-contents :lines 3-5
```

Markdown writes a transclusion as a paragraph that holds one link followed by a `<!-- transclude -->` comment. GitHub and other renderers show a working link, so the file still reads correctly outside Squid.

```markdown
[Typography](design.md#typography) <!-- transclude -->

[Typography rule](id:5d1e8a2c-6f3b-4a7d-8e9c-1b2a3c4d5e6f) <!-- transclude excerpt 200 -->
```

The link inside a transclusion follows the normal [link resolution](#link-syntax-and-resolution) rules. A transclusion can target:

- a whole document
- a heading, by ID or anchor; the transclusion includes the heading's subtree
- a fragment

A transclusion of an external URL is not expanded. It renders as a plain link with a warning diagnostic.

### Transclusion options

The style engine picks the default display mode for each target kind, through `.transclusion` style rules (see [Typography and Style Engine](#typography-and-style-engine)). A transclusion may override it in the source:

| Option | org | Markdown |
|---|---|---|
| display mode | `:squid-display inline`, `block-quote`, `excerpt 200`, or `full` | `<!-- transclude inline -->`, `block-quote`, `excerpt 200`, or `full` |
| omit the target heading's own line | `:only-contents` | `<!-- transclude only-contents -->` |
| restrict to lines of the transcluded content | `:lines 3-5` | `<!-- transclude lines 3-5 -->` |

`:only-contents` and `:lines` keep their org-transclusion meaning. The display option carries a `squid-` prefix in org so it can't collide with a future org-transclusion option. Squid keeps other org-transclusion options in the syntax tree and ignores them.

### Transclusion behaviour

Transclusions are always live. The file stores only the reference, and Squid renders the target's current content every time. Squid extracts the content from the target's authoritative source range, so code indentation and line layout survive, and styles it with the theme of the document that shows the transclusion. A transclusion whose target doesn't resolve renders as a broken reference with its unresolved reason. Squid keeps no copy of transcluded content, neither in the file nor in the index.

A rendered transclusion is read-only. Editing transcluded text means navigating to the source, which is one action. This keeps every edit transaction inside one document. In the presentation model, transcluded content is generated content with no source mapping in the transcluding document (see Milestone 4).

Transclusions inside transcluded content expand too, up to a fixed depth that the caller can configure. Past that depth, or when Squid detects a cycle (A transcludes B, which transcludes A), the inner transclusion renders as a plain link and gets a warning diagnostic.

Transclusions count as references to their target. They appear in backlinks next to links, marked as transclusions.

### Transclusion model

```swift
public struct FragmentID: Sendable, Hashable {
    public let rawValue: String
}

public struct Transclusion: Sendable, Equatable {
    public var target: LinkTarget
    /// `nil` lets the style engine decide.
    public var displayMode: TransclusionDisplayMode?
    public var selection: TransclusionSelection
    public var citation: CitationStyle?
    public var span: SourceSpan?
}

public struct TransclusionSelection: Sendable, Equatable {
    /// org-transclusion's `:only-contents`.
    public var omitsHeadingLine: Bool
    /// 1-based lines of the transcluded content.
    public var lines: ClosedRange<Int>?
}

public enum TransclusionDisplayMode: Sendable, Equatable {
    case inline
    case blockQuote
    case excerpt(maxLength: Int?)
    case full
}
```

Transclusions and links share `LinkTarget` (see [Link model](#link-model)). `DocumentLink` gains a `kind` that says whether a reference is a link or a transclusion, so backlinks can tell them apart.

"Transclusion" is the name for this feature, matching org's `#+TRANSCLUDE:` keyword. "Quote" means only the block quote construct (Markdown `>`, org `#+BEGIN_QUOTE`, `Block.quote`, `StyleSelector.quote`). The code still uses the older names `QuotedReference`, `QuoteDisplayMode`, and `EditorModel.quotedReferences`; they get the new names when the feature is implemented.

### Code and verbatim text

For the planned extension, verbatim text ranges and LSP symbol regions can also be referenced or transcluded. Extract transcluded content from authoritative source ranges so code indentation and line layout survive. The [LSP document symbol model](https://github.com/microsoft/language-server-protocol/blob/gh-pages/_specifications/lsp/3.18/language/documentSymbol.md) supplies declaration and selection ranges, but neither ranges nor symbol names guarantee durable identity across edits.

Keep temporary navigation locations separate from persistent `FragmentID` values. Durable code-fragment references need an identity and reconciliation policy before automatic updates can be promised; moved, renamed, or deleted symbols must not silently retarget a transclusion. A whole code block with a fragment ID is an ordinary fragment and needs none of this.

This gives Squid some Roam-like reuse capability without making block references the foundation of the editor.

## Comparison to Roam-like Systems

Squid can support Roam-like features, but it should not be designed as a Roam clone.

Roam-style systems are typically:

```text
graph-first outliners
```

Squid should be:

```text
structured-document-first, typography-aware, source-preserving
```

Roam-like features that Squid may support later:

- backlinks
- linked references
- unlinked mentions, as a search for a document's title in other documents' text; results are never stored as links, never appear in backlinks, and never count as broken links
- referenceable fragments
- transclusion
- document graph navigation
- search-based query views

But Squid should avoid making "everything is a block" the core model.

## Product Identity

Squid is best described as:

> A Swift 6 structured-document engine for org-mode and Markdown, with loss-preserving parsing, normalized semantics, precise typography, cross-document linking, referenceable fragments, and transclusion.

The planned general-text and source-code extension broadens the input formats while retaining that identity. Verbatim source and optional LSP annotations make code navigable and referenceable without requiring Squid to implement compiler semantics for every language.

Its strongest differentiator is not graph-based knowledge management alone. Its differentiator is the combination of:

- plain-text source formats
- semantic parsing
- source fidelity
- precise typography
- native rendering potential
- user-controlled style rules
- structural document links
- referenceable fragments

## Non-Goals

Squid should not initially try to be:

- a complete org-mode implementation
- a complete Markdown ecosystem implementation
- an org-roam clone
- a Roam clone
- a WebView-first Markdown previewer
- a fully opinionated writing environment
- a graph-first knowledge-management product
- a compiler or a complete programming-language AST for every source language
- an IDE feature suite as part of the initial LSP analysis extension

These may influence features, but they should not define the core architecture.

## Initial Implementation Phases

Squid has two roadmap tracks (decided 2026-12-03):

- **Engine track:** Phases 1 to 6 below, the document model, parsers, styles, index, and transclusion. None of it needs the editor. It goes first, starting with Phase 4, because typography is the core concern and Milestone 4 needs style resolution.
- **Editor track:** the milestones in [Shared Editor Implementation Plan](#shared-editor-implementation-plan), which replace Phase 7. They follow the engine track; Milestone 1 (Linux) is postponed. Milestone 7 joins the tracks by connecting the index and transclusion services to live editing sessions and the host.

Each phase states its status as of 2026-12-03.

### Phase 1: Core model

Status: done, except metadata. `Metadata` exists, but no parser fills it yet; org keywords and Markdown front matter arrive with Phase 5.

- `SourceLocation`
- `SourceSpan`
- `Document`
- `Block`
- `Inline`
- basic metadata
- basic diagnostics

### Phase 2: Minimal parsers

Status: done. Lists, emphasis, and inline code were added beyond this list.

- org headings
- org paragraphs
- org links
- org source blocks
- Markdown headings
- Markdown paragraphs
- Markdown links
- Markdown fenced code blocks

### Phase 3: Normalization

Status: done for every construct the parsers handle.

- convert org syntax tree to Squid semantic AST
- convert Markdown syntax tree to Squid semantic AST
- preserve source spans
- preserve raw nodes where needed

### Phase 4: Style engine

Status: data types only (`StyleSelector`, `TextStyle`, `BlockStyle`, `StyleRule`). Style resolution and the `AttributedString` conversion are not implemented. Next on the engine track.

- style selectors
- text styles
- block styles
- style resolution
- conversion to `AttributedString` or `NSAttributedString`

### Phase 5: Document index

Status: designed (see [Cross-Document Links](#cross-document-links)); only placeholder data types exist.

- org property drawers (file and heading level), Markdown front matter, and Markdown heading ID comments, needed for stable IDs
- stable document IDs, with ID-insertion edits for documents that lack one
- heading IDs in the shared namespace, assigned when Squid creates a link to the heading
- workspace roots and path, `id:`, and anchor resolution
- document summaries
- outgoing links
- backlinks
- broken links, with an unresolved reason
- link-rewriting edits for rename and move

### Phase 6: References and transclusion

Status: designed (see [Referenceable Fragments and Transclusion](#referenceable-fragments-and-transclusion)); only placeholder data types exist.

- fragment IDs: org `#+ATTR_SQUID: :id`, Markdown `<!-- id: … -->`, stored as `id` on addressable blocks
- `#+TRANSCLUDE:` and Markdown `<!-- transclude -->` parsing, with display and selection options
- transclusion resolution, live rendering from source ranges, and broken-reference reporting
- nested transclusion expansion with a depth limit and cycle detection
- transclusions in backlinks via `LinkKind`

### Phase 7: Editor integration

Status: replaced by the editor track, Milestones 2 to 8 in [Shared Editor Implementation Plan](#shared-editor-implementation-plan). They cover the editing model, selection mapping, source-to-AST synchronization, incremental parsing, and renderer integration. `EditorModel` currently holds data; it does not implement these editing capabilities.

### Planned extension: General text and source code

This engine extension can proceed independently of the native editor integration in Phase 7:

1. Introduce shared source documents with exact text, identity, URI, and revision; add verbatim text and whole-file code projections.
2. Add reusable source-position maps and revision-associated annotation models.
3. Implement the optional `SquidLSP` module with document synchronization, symbols, semantic tokens, and diagnostics.
4. Connect available analysis to typography, indexing, and temporary referenceable regions. Define durable fragment reconciliation before supporting persistent symbol transclusions across revisions.

Each new source target needs a matching test target under the existing coverage gate. Acceptance scenarios include:

- exact source round trips for empty files, tabs, blank lines, trailing spaces, mixed line endings, and missing final newlines
- general text containing org/Markdown markers remains verbatim
- Unicode and line-ending position conversions, including external ranges within grapheme clusters
- full and incremental synchronization, delayed responses, revision invalidation, and server restart
- unsupported capabilities, flat and hierarchical symbols, partial token coverage, malformed code, and server failure
- transclusion extraction preserves code layout and stale symbol ranges do not become current reference targets

Use deterministic fake-server tests for protocol and lifecycle behavior, complemented by integration checks against a configured real server. The extension does not change the existing org-mode and Markdown parsing contracts.

## Shared Editor Implementation Plan

This plan delivers a reusable editing engine, a terminal proof on macOS, and a graphical proof on macOS. Swift remains the proposed implementation language. These are planned deliverables, not claims of current support.

### Platform scope (decided 2026-12-03)

Linux and Windows are postponed. macOS is the only target platform until the typography requirements are met there. The maintainer doubts those requirements can be met easily on other platforms' text stacks, so proving them on macOS comes before any portability work.

What this means for the plan:

- Milestone 1 (Linux compatibility) is postponed. Delivery starts with Milestone 2.
- The terminal proof in Milestone 5 targets macOS only.
- The transport evaluation is postponed, and the engine runs in-process. See [Process boundary and future network transport](#process-boundary-and-future-network-transport).
- The engine stays portable at low cost. Engine targets (`SquidCore`, the format parsers, `SquidNormalize`, `SquidStyle`, `SquidIndex`, `SquidReferences`, `SquidEditor`, and the proposed shared targets) use only the Swift standard library and Foundation. AppKit, TextKit, and Core Text belong in frontend and rendering adapters. There is no Linux CI, so nothing enforces this beyond review.
- The Linux and Windows material below, and in `Docs/editor_foundation_handoff.md`, stays as the starting point for when the work resumes. It doesn't describe current plans.

Future cross-machine frontend/backend communication must remain possible. End-to-end editing latency, tail latency, CPU, and memory use drive transport selection; a library's maximum message throughput is not sufficient evidence of editor performance. Local delivery comes first, but session interfaces must be asynchronous and serializable from the outset.

### Language and platform direction

Postponed together with Linux and Windows (see [Platform scope](#platform-scope-decided-2026-12-03)); kept for when that work resumes.

Swift is supported on Linux with official toolchains and containers, [Swift Package Manager](https://www.swift.org/install/linux/), [Foundation](https://github.com/swiftlang/swift-corelibs-foundation), and [Swift Testing](https://github.com/swiftlang/swift-testing). Squid's current source targets do not import UI frameworks. The manifest's `.macOS(.v14)` entry sets the Apple deployment minimum; it does not itself prohibit Linux builds. Linux compatibility must nevertheless be established by compiling and running the actual package and tests there.

| Language | Assessment for Squid |
|---|---|
| Swift | Proposed default: preserve existing parsers, models, and tests; validate Linux behavior and distribution first. |
| Rust | Strong alternative if measured portability, deployment, or integration requirements justify a rewrite. Its ownership system provides compile-time memory-management checks; the existing Swift implementation would need porting, and a Swift graphical frontend would need an interoperability boundary. |
| C++ | Consider when integration with a particular C++ UI or library stack becomes decisive. A rewrite introduces new ownership, Unicode, build, and API-design work; Linux support alone does not justify it. |
| C | Useful for narrow platform interfaces and an eventual foreign-function interface. A full engine rewrite would require explicit memory ownership and replacements for Swift's value models and Unicode operations. |

These are project tradeoffs, not comparative performance results. See [Rust ownership](https://doc.rust-lang.org/book/ch04-01-what-is-ownership.html), [Rust FFI](https://doc.rust-lang.org/nomicon/ffi.html), and [Swift C/C++ interoperability](https://www.swift.org/documentation/cxx-interop/). A native dependency can be isolated behind an adapter without migrating the engine.

Use native Linux builds for initial validation. The [Swift Static Linux SDK](https://www.swift.org/documentation/articles/static-linux-getting-started.html) is a later executable-distribution option: it requires a matching open-source toolchain and statically available dependencies, and does not support dynamic loading. Do not assume it solves packaging of a graphical toolkit or every Foundation/process API. Language-server executables remain separately configured dependencies.

### Module and ownership boundaries

- `SquidCore`: format-neutral source identity, revisions, byte ranges, annotations, and semantic document values; no frontend or LSP process dependency.
- Proposed `SquidText`: indexed editable text storage, immutable snapshots, and coordinate conversion; depends only on `SquidCore`.
- `SquidNormalize`: retain existing normalization and produce source mappings alongside semantic projections. Parser adapters stay in the format modules or integration layer.
- `SquidStyle`: resolve user rules into presentation styles, including capability-appropriate terminal themes.
- Proposed `SquidPresentation`: content runs, decorations, and source-to-presentation mappings; depends on `SquidCore` and `SquidStyle`, with no terminal or graphical geometry.
- `SquidEditor`: coordinate editing sessions, commands, history, and view state above text storage and presentation; consume format analysis through an explicit adapter contract. Preserve `EditorModel` as a compatible data projection during migration.
- `SquidIndex` / `SquidReferences`: consume current analysis for indexing, resolution, and reference updates. Proposed `SquidLSP` remains optional and supplies annotations through the same analysis boundary.
- Frontend proofs live in separate example packages so AppKit dependencies never enter engine targets. Each frontend owns its event loop, platform resources, layout, and rendering.

A document session owns authoritative text, history, and the current revision. Each attached view owns its caret/selection, viewport, folds, and presentation mode. Serialize document mutations through one session owner; send immutable `Sendable` snapshots to background analysis and frontend adapters. Keep UI isolation in graphical adapters rather than applying `@MainActor` to the engine.

### Process boundary and future network transport

Keep the engine usable in-process and place process/network transport in an adapter above it. Define a versioned service contract using document/session IDs, canonical source byte ranges, expected revisions, transaction IDs, acknowledgements, incremental updates, and snapshot resynchronization. RPC request IDs correlate replies; transaction IDs separately prevent duplicate application after uncertain delivery. Shared-memory buffer handles and process pointers must never be required by the portable contract.

The backend owns authoritative document state and serializes mutations. Frontends retain renderable content and pending commands, own layout and input composition, and receive updates asynchronously. Cursor hit testing, scrolling, and repaint must not wait for a synchronous RPC. The client design must allow immediate local feedback and reconciliation of pending edits; a network transport cannot eliminate network round-trip latency.

The transport evaluation below is postponed (see [Platform scope](#platform-scope-decided-2026-12-03)). The engine runs in-process for now. The contract rules above still apply, so a transport can be added later without changing the engine.

Evaluate the following candidates before selecting a production transport:

| Candidate | Purpose of the comparison |
|---|---|
| gRPC with Protocol Buffers | Baseline for typed cross-language services and bidirectional network streams; validate the complete implementation on Windows and reconcile its macOS deployment requirements. |
| Framed TCP with Protocol Buffers | Simpler binary baseline to measure RPC-framework overhead; framing, correlation, bounded queues, and lifecycle handling remain implementation responsibilities. |
| Zenoh with optional shared memory | Evaluate one messaging abstraction with network delivery and local payload optimization; validate C/Swift integration and the exact shared-memory feature/API version on all target platforms. |

gRPC remains a candidate rather than being rejected because of SwiftNIO's Windows gaps. The protocol, its concrete runtime, and the engine language are separate choices. Avoid committing the core to any networking runtime before platform validation. See [gRPC performance guidance](https://grpc.io/docs/guides/performance/) and [Zenoh transport optimization](https://zenoh.io/blog/2026-08-17-zenoh-1.10/).

Use persistent asynchronous sessions, incremental changes, and bounded queues. Keep bulk snapshot/annotation transfers from starving edit acknowledgements; test scheduling and flow control under simultaneous traffic. Separate RPC streams do not by themselves guarantee isolation when they share a connection. Shared memory is an optional local optimization for large buffers, with ordinary serialized network delivery available for the same content. Plain TCP/gRPC does not automatically acquire a shared-memory data path.

Prototype the transports using the same transaction/update traces before building the full editing engine, then rerun measurements with the real engine. Measure acknowledgement latency at the 50th, 95th, and 99th percentiles, idle and loaded CPU, allocations, copy costs, and sustained memory use. Cover small edits, 1 MiB/10 MiB snapshots, slow readers, bursts, abrupt disconnection, lost acknowledgements, reconnect, and backend restart on macOS, Linux, and native Windows. Include two-machine runs and controlled round-trip delays; distinguish immediate frontend feedback from authoritative backend acknowledgement.

Future remote deployment requires authenticated/encrypted connections and explicit backend workspace identity. Resolve document URIs, file access, save operations, and language-server configuration in that workspace; frontend file dialogs request backend operations rather than assuming a shared filesystem. Recovery must distinguish an acknowledged edit from a durably persisted edit. Collaborative conflict merging is a separate capability from connecting a frontend to a remote authoritative backend.

### Milestone 1: Establish Linux compatibility (postponed)

Postponed on 2026-12-03 (see [Platform scope](#platform-scope-decided-2026-12-03)). The macOS part already exists: CI runs tests, the coverage gate, and a release build on macOS.

- Run the existing package's debug tests and release build on macOS and Ubuntu 24.04 x86_64, using pinned released Swift 6 toolchains. Add Linux arm64 as a separate validation job before claiming support for that architecture.
- Correct demonstrated API or behavior differences while preserving existing parsing contracts. Keep the macOS deployment minimum; do not add a fictitious Linux deployment entry to `Package.swift`.
- Make `Scripts/coverage.sh` locate platform-specific test binaries and matching LLVM coverage tools instead of assuming an Xcode bundle and `xcrun`. Enforce the existing line/region coverage goal for shared targets on both operating systems.
- Establish CI for tests, coverage, and release compilation. Record exact tested toolchain and OS versions. Retain Swift unless actual failures reveal an unmet requirement that cannot reasonably be resolved through platform adapters.

Acceptance: existing tests pass on both operating systems, coverage is reported for the correct binaries, and a minimal Linux executable links and consumes Squid. Cross-compilation alone is insufficient evidence of runtime support.

### Milestone 2: Source storage and coordinate maps

- Add shared source documents containing exact text, URI, format/language identity, and revision. Support verbatim general text and standalone code without requiring a language server.
- Implement indexed storage behind a value-oriented snapshot API. Use a balanced piece tree with retained source chunks and cached UTF-8, UTF-16, and line metrics so edits and snapshots avoid copying the complete document. Account for CRLF and Unicode boundaries across pieces; use a simple string model as the test oracle.
- Expose snapshot range reads, line lookup, and atomic range replacements. Source byte offsets are authoritative. Provide checked conversions for source locations and LSP UTF-8/UTF-16 positions, including scalar boundaries within a grapheme cluster.
- Preserve existing line terminators and choose the document's first terminator for newly inserted line breaks, defaulting to LF when none exists. Keep grapheme boundaries for user-facing caret movement distinct from external analysis ranges.

Acceptance: randomized edits match the string oracle; snapshots remain unchanged after subsequent edits; empty files, CRLF splits, non-ASCII text, and missing final newlines round-trip exactly. Benchmark localized edits and range lookup on 100 KiB, 1 MiB, and 10 MiB fixtures, including a long-line fixture.

The storage approach follows the indexed-chunk rationale in [VS Code's text-buffer implementation](https://code.visualstudio.com/blogs/2018/03/23/text-buffer-reimplementation); its reported performance is not evidence of Swift performance. Validate Squid's own implementation and snapshot costs.

### Milestone 3: Transactions, history, and view state

- Define shared insert/delete/replace, selection, movement, undo, and redo commands. Key bindings remain outside the engine. Screen-relative movements are resolved by the frontend's layout into logical positions before updating selection.
- Validate transactions against an expected source revision. Apply non-overlapping edits atomically, reject invalid ranges or stale revisions without partial changes, and emit a change set with the new revision and affected ranges.
- Group undo using explicit command/typing/composition boundaries. Treat a committed input composition as one history action; canceling composition restores the pre-composition state. Native marked-text presentation stays in the graphical adapter.
- Bound retained history through a configurable budget and release source chunks no longer referenced by live snapshots or history. Test history eviction without invalidating current text or snapshots.
- Track selections as anchor/head positions with insertion affinity and transform them through edits. Maintain independent view states over one document. Collapsing deletions move affected anchors to the replacement boundary; generated transclusions are read-only and navigate to their source.

Acceptance: command replay produces identical source and history regardless of input adapter; undo/redo restores exact text; selection transforms work across insertions and deletions; two views retain independent carets and viewport state.

### Milestone 4: Synchronization and mapped presentation

- Introduce an analysis adapter receiving immutable source snapshots and returning revision-associated syntax, semantic content, diagnostics, and origin mappings. Adapt the current org/Markdown parsers; add verbatim and whole-file code projections.
- Build explicit mappings from visible content to source ranges, including removed delimiters, transformed line endings, and generated content. Retain this mapping alongside normalization rather than expecting semantic `Inline.text(String)` to recover source positions.
- First deliver source-mode editing. Enable rendered editing only for regions with a defined mapping and source replacement operation; initially keep complex transformed regions read-only. Boundary affinity determines insertion around hidden markup. Never regenerate the whole source from the semantic AST for a local edit.
- Resolve styles and decorations into immutable presentation snapshots. Emit revisioned change notifications, invalidate affected projections and analysis, and reject late results for older revisions. Make source editing available while analysis is pending.
- Begin with background full parsing as a correctness baseline. Add incremental parsing/normalization and presentation invalidation where profiling shows full work exceeds the interaction budget. Require incremental results to match full analysis, with full recomputation on ambiguous invalidation.

Acceptance: source/presentation round trips work for headings, emphasis, links, lists, and code; cursor placement in `**hello**` maps to the intended source boundary; normalized newlines do not shift source positions; stale analysis cannot replace current presentation.

### Milestone 5: Prove terminal and graphical frontends

- Build a minimal terminal editor for macOS using POSIX terminal input and a documented VT-style output subset. Cover resize, text insertion, navigation, selection, scrolling, bracketed paste, undo/redo, and explicit terminal capability settings. Limit compatibility claims to tested terminals.
- Implement cell-width and wrapping policy in the terminal adapter, including tabs, combining sequences, wide characters, emoji, and ambiguous-width settings. Escape source control characters for display so content is not interpreted as terminal commands. Repaint affected visible regions.
- Build a macOS graphical proof using AppKit and TextKit 2. Cover proportional fonts, native composition, selections, hit testing, viewport changes, clipboard, and accessibility. Apply the same shared transactions rather than letting native text storage become an independent authority.
- Keep graphical glyph coordinates and terminal cell coordinates separate. Each adapter exposes logical navigation/hit-test results and consumes the shared mapped presentation. Test different themes without document rewrites.

Acceptance: both frontends replay the same edit scenarios to identical source and undo results. PTY tests verify terminal input and cleanup; native integration tests verify composition and caret mapping. Changes in one view are visible in the other without sharing viewport state.

### Milestone 6: Add optional code analysis

- Implement the documented `SquidLSP` lifecycle, capability negotiation, full/incremental synchronization, cancellation, and restart handling after the source/session contracts are stable.
- Start with symbols, semantic tokens, and diagnostics. Normalize them into source annotations, preserve flat versus hierarchical outlines, and bind responses to document revisions. Account for unversioned diagnostic notifications explicitly.
- Validate transport and lifecycle with deterministic fake servers and exercise caller-configured real servers on macOS. Unavailable servers or unsupported features must leave editing and source preservation operational.

Acceptance: Unicode coordinates, delayed replies, server crashes, and unsupported capabilities cannot corrupt source or apply stale annotations. Standalone source files still work with no server configured.

### Milestone 7: Indexing, references, and host integration

- Connect the index and transclusion services from Phases 5 and 6 to live editing sessions and current analysis; keep code-symbol relationships separate from org/Markdown document links. Update derived indexes after edits and document identity changes.
- Deliver ID-insertion and rename/move link edits as transactions through the host. The host applies ID insertions without prompting and applies link rewrites only after the user confirms (see [Cross-Document Links](#cross-document-links)).
- Support source-based text/code excerpts with exact layout. Persistent symbol references require explicit fragment identity and reconciliation; changed or missing targets remain unresolved rather than silently moving to another symbol.
- Define host contracts for load/save, savepoint/dirty state, and external source replacement. The backend host owns workspace file access, encoding policy, atomic file writes, and filesystem watchers; frontends own file dialogs and clipboard. File dialogs address the backend workspace when processes run on different machines. External replacement invalidates revisions and analysis through the shared session.

Acceptance: excerpts preserve whitespace, deleted targets are reported, stale ranges are never treated as current targets, and save/load preserves source through the host contract. Concurrent external changes are reported rather than silently overwriting unsaved edits.

### Milestone 8: Performance and delivery gates

- Record storage, snapshot, parsing, projection, position lookup, transport, and visible-layout timings separately. Use deterministic edit traces and document test hardware. As an initial local target, localized editing and visible updates on the 1 MiB fixture should fit a 16 ms frame budget at the 95th percentile in release builds, excluding asynchronous language-server work. Remote acknowledgement timings include network delay and are reported separately from the frontend frame budget.
- For larger documents, keep source edits and viewport rendering responsive while analysis runs asynchronously. Do not promise every full parse or language-server response within one frame. Investigate regressions with profiles before changing the language or storage design.
- Run meaningful property, replay, Unicode, concurrency, and adapter tests. Create a test target with each new shared source target and preserve the 100% line/region coverage goal. Track example/frontend integration coverage separately.
- Maintain source-compatible existing parser APIs where possible; document any public API changes and apply the project's versioning rules per implemented code change. Update this design, `AGENTS.md`, and `UPDATES.md` as milestones land. Commit only when requested.
- Ship for macOS. Linux and Windows delivery are postponed (see [Platform scope](#platform-scope-decided-2026-12-03)). When they resume: native Linux builds first, static executable packaging as a separate milestone if a self-contained terminal distribution is needed, and further distributions, architectures, and GUIs only after their actual dependencies and runtime behavior pass validation.

The editor foundation is ready when both frontend proofs share the source/session APIs, preserve edits and history, map positions correctly, and pass macOS validation. The reference and LSP milestones enrich that foundation without becoming prerequisites for basic editing.

## Known Open Issues

Recorded 2026-12-03. These are known gaps; the settled decisions in this document stand.

Design details still to specify:

- **GitHub anchors and ID comments.** The doc assumes GitHub ignores a heading's `<!-- id: … -->` comment when it builds the anchor. Nobody has verified this yet.
- **Slug algorithm.** "GitHub-style" is not specified precisely, for example how Unicode, punctuation, and emoji are handled. Implementation needs a written rule and test cases.
- **Re-resolving broken links.** When a document or ID appears, the index must find the unresolved links that name it without scanning all of them. The lookup structure is not designed.
- **ID insertion into open documents.** The host applies ID-insertion edits without prompting. Nothing says what happens when the target document is open with unsaved edits; the edit should probably go through that document's session.
- **Markdown `id:` links outside Squid.** GitHub and other renderers show `[x](id:…)` as a link that goes nowhere. This is an accepted trade-off, but the doc doesn't recommend path links for files that are mostly read elsewhere.

Known limitations, accepted for now:

- **org list items** can't be referenced on their own, because org doesn't allow affiliated keywords on items.
- **Sub-block ranges and code symbols** have no durable identity. They need the reconciliation policy described in [Code and verbatim text](#code-and-verbatim-text).
- **Code lags the design.** `LinkTarget.path`, `ReferenceTarget`, `QuotedReference`, `QuoteDisplayMode`, and `EditorModel.quotedReferences` still exist in `Sources/` under their old shape and names.

Decisions still open (from `Docs/editor_foundation_handoff.md`), not postponed:

- durable recovery storage for unsaved edits
- the strategy for invalidating analysis results after edits
- minimum deployment versions for dependencies

Postponed with Linux and Windows (see [Platform scope](#platform-scope-decided-2026-12-03)): the production transport and runtime, the Windows and Linux GUI toolkits, and any language migration.

## Design Principle Summary

The central design principles are:

- Preserve source syntax where it matters.
- Keep authoritative source text and its revision separate from derived representations.
- Normalize meaning separately from syntax.
- Keep typography out of the parser.
- Make visual style user-controlled.
- Treat optional language analysis as revision-associated annotations.
- Support document links structurally.
- Support referenceable fragments without adopting a block-only model.
- Treat transclusions as rendered references, not copied content.
- Keep Squid flexible enough to support multiple editor experiences.

The shortest version:

> Squid should make structured plain-text documents editable, linkable, referenceable, and beautifully typeset — without forcing an opinionated workflow or rendering model.
