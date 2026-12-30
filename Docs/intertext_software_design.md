# Intertext Software Design

**Structured document engine for org-mode and Markdown**

**Planned extension: verbatim general text and source code with optional LSP analysis**

*Author: Heiko*

---

## Overview

Intertext is a Swift 6 structured-document engine for transforming org-mode and Markdown documents into internal representations that can power a highly customizable editor.

The planned extension brings general text and standalone source code into the same document-processing architecture. General text remains verbatim; source code gains optional language analysis through the Language Server Protocol (LSP). These capabilities are design targets and are not yet implemented. The extension concerns the reusable engine; editing surfaces belong to frontends outside Intertext.

Intertext is a headless engine: it contains no terminal or graphical user interface (decided 2026-12-03). Editors built on Intertext live outside this repository; this document calls them *frontends*. Every frontend uses the same source storage, editing operations, analysis, and resolved styles, and owns its own input handling, layout, and rendering. Keeping UI code out means Intertext never has to choose a GUI toolkit for any platform. The staged delivery plan is in [Shared Editor Implementation Plan](#shared-editor-implementation-plan).

Intertext is not merely a Markdown editor, an org-mode clone, or a graph-note application. Its central purpose is to provide a document engine with:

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
Presentation snapshot with resolved styles and source mappings
  ↓
Frontend layout and rendering (outside Intertext)
```

The major layers are:

- Parser
- Syntax AST
- Semantic AST
- Style engine
- Document index
- Reference graph
- Editing engine (sessions, transactions, history, presentation mapping)

Rendering is not a Intertext layer; frontends own it.

Intertext should remain format-aware without being format-bound. org-mode and Markdown are input/source formats, but the editor should operate on Intertext's internal document model.

The planned shared architecture retains an authoritative source document before deriving format-specific representations:

```text
Source document: exact text, format/language identity, URI, revision
  ├─ Org / Markdown → loss-preserving syntax tree → normalized Document
  ├─ General text   → verbatim content           → normalized Document
  └─ Source code    → whole-file code content    → normalized Document
                   → optional language server  → source-range annotations

Document + available annotations → style engine → presentation snapshot → frontend
```

Language-server results enrich the document asynchronously. They do not replace the source text or require every supported language to produce a local syntax tree. Content remains usable when analysis is unavailable.

## Swift Package Layout

A possible Swift package structure:

```text
Intertext/
  Sources/
    IntertextCore/
      Document.swift
      Block.swift
      Inline.swift
      SourceSpan.swift

    IntertextOrg/
      OrgParser.swift
      OrgSyntax.swift

    IntertextMarkdown/
      MarkdownParser.swift
      MarkdownSyntax.swift

    IntertextNormalize/
      Normalizer.swift

    IntertextStyle/
      StyleRule.swift
      TextStyle.swift
      BlockStyle.swift

    IntertextIndex/
      DocumentIndex.swift
      DocumentLink.swift
      LinkTarget.swift
      FileKey.swift
      HeadingID.swift
      FragmentID.swift

    IntertextReferences/
      Transclusion.swift

    IntertextEditor/
      EditorModel.swift
      EditingSession.swift
      EditCommand.swift
      EditHistory.swift
      Selection.swift
      Transaction.swift

    IntertextWorkspace/
      Workspace.swift
      MovePlan.swift
      TransclusionExpansion.swift
      LinkCreation.swift

    IntertextPresentation/
      DocumentAnalyzer.swift
      PresentationSnapshot.swift
      PresentationBlock.swift
      PresentationTracker.swift

    IntertextText/
      SourceDocument.swift
      TextSnapshot.swift
      TextTree.swift
      TextPosition.swift

    IntertextCode/
      LanguageTable.swift
      CommentSyntax.swift
      CodeHeader.swift

    IntertextHost/
      LiveWorkspace.swift
      ChangeSet.swift
      RecoveryJournal.swift
```

`IntertextWorkspace` (since v0.8.0) depends on the parsers, `IntertextNormalize`, and `IntertextIndex`. It parses, normalizes, and indexes files, and generates the format-specific edits the format-free index can't: ID insertions, link creation, and move plans. Since v0.9.0 it also expands transclusions.

`IntertextPresentation` (since v0.12.0) runs the parsers, the normalizer, and the style engine over one source revision and flattens the result into presentation snapshots that map back to the source.

`IntertextEditor` (since v0.11.0) adds editing sessions on top of `IntertextText`: commands, revision-checked change sets, undo history, and per-view selections.

`IntertextText` (since v0.10.0) depends only on `IntertextCore`. It holds source text as immutable snapshots and converts between byte offsets, `SourceLocation`s, and LSP positions. The `IntertextTextBenchmark` executable in `Benchmarks/` times it and is not part of the library product.

`IntertextHost` (since v0.14.0) joins the engine and editor tracks: `LiveWorkspace` keeps a workspace and an editing session together and defines the host contract for loading, saving, file watching, and crash recovery. It depends on `IntertextWorkspace`, `IntertextEditor`, `IntertextText`, `IntertextIndex`, and `IntertextCode`.

`IntertextCode` (since v0.13.0) depends only on `IntertextCore`. It knows the languages Intertext recognizes by file name, their comment syntax, and the `intertext-id:` marker that gives a source code file its ID. `IntertextNormalize`, `IntertextWorkspace`, and `IntertextPresentation` use it for text and code documents.

This keeps parsing, semantics, typography, indexing, references, and editor behavior separate.

The extension proposes an optional `IntertextLSP` module for language-server communication and lifecycle management. It consumes shared source and analysis models from `IntertextCore`; the core must remain independent of LSP transport, server processes, and language-specific tooling. This module is not yet declared in `Package.swift`. The existing parser, normalization, style, index, reference, and editor boundaries remain in place.

## Two-Layer AST Design

Intertext should keep source representation separate from normalized meaning. Org-mode and Markdown use the two AST layers below. General text and source code share the source-document foundation without requiring a format-specific syntax tree.

### Shared source document

A source document owns exact source text, format identity, optional programming-language identity, document URI, and revision. It is the authority for source extraction, analysis requests, and future rewriting. Existing syntax trees should be associated with the source revision they describe.

Implemented in v0.10.0: `SourceIdentity` (URI, `SourceFormat`, optional language) and `SourceRevision` live in `IntertextCore`; `SourceDocument` in `IntertextText` pairs them with a `TextSnapshot`. `SourceDocument.replace` applies one range replacement and advances the revision, or throws and changes nothing. Associating syntax trees with revisions is Milestone 4's analysis adapter.

Preserve tabs, blank lines, trailing spaces, and original line terminators. The semantic model is a derived projection: existing org-mode and Markdown normalization changes line endings, drops the spaces and tabs that start prose lines, and drops blank-line trivia, so it cannot reconstruct the original source. Language servers must receive the original source rather than normalized text. This design operates on decoded text; file encoding and binary-file support are outside this extension.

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

The second layer is Intertext's normalized document model.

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
    case paragraph(Paragraph)
    case list(ListBlock)
    case codeBlock(CodeBlock)
    case quote([Block])
    case table(Table)
    case thematicBreak(SourceSpan?)
    case transclusion(TransclusionBlock)
    case verbatim(VerbatimBlock)
    case raw(RawBlock)
}
```

Inline model:

```swift
public enum Inline: Sendable, Equatable {
    case text(String)
    case emphasis([Inline])
    case strong([Inline])
    case underline([Inline])
    case strikethrough([Inline])
    case code(String)
    case link(Link)
    case image(Image)
    case lineBreak(SourceSpan?)
    case raw(RawInline)
}
```

The semantic AST should be suitable for analysis, rendering, indexing, and editor operations.

### Verbatim content and analysis annotations

Status: the projections and annotation models are implemented in v0.13.0; analysis that produces annotations waits for the optional LSP module. `SourceFormat` has `.text` and `.code`, with a code document's language in `SourceIdentity.language`. `Normalizer().normalize(text:)` projects plain text into one `VerbatimBlock`, a new `Block.verbatim` case, and `normalize(code:language:)` projects a code file into one whole-file `CodeBlock`. Both keep the source byte for byte, line terminators included: unlike a code block inside org or Markdown, the whole-file block isn't normalized to LF, so its origin maps every offset to itself. Both projections always have one block, so an empty file still has a place for the caret. The annotation models live in `IntertextCore`: `SourceAnnotations` (symbols as a hierarchical or flat `SymbolOutline`, `TokenClassification`s, `AnalysisDiagnostic`s, each over UTF-8 ranges of one revision, each `nil` when the analysis didn't produce it), and `AnnotationTracker`, which keeps each kind separately and replaces it only with an answer for the same or a newer revision. A kind reports `unavailable`, `current`, or `stale` with the revision it describes.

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

### External position mapping

Intertext's scanner currently uses UTF-8 byte offsets, one-based lines, and one-based grapheme-cluster columns. LSP positions use zero-based lines and offsets in a negotiated encoding, with UTF-16 as the default. These columns cannot be copied directly into `SourceLocation`. See the [LSP position specification](https://github.com/microsoft/language-server-protocol/blob/gh-pages/_specifications/lsp/3.18/types/position.md).

A reusable position map must convert between external positions and canonical source byte ranges for the exact source revision. Handle UTF-8 and UTF-16, emoji, combining characters, CRLF/CR/LF, and end-of-file positions. External ranges can end inside a grapheme cluster; preserve their byte boundaries rather than silently rounding them to Swift `Character` boundaries. Adapters must account for the current source-slicing helpers' character-boundary restriction.

Build the line index once per source snapshot and reuse it across analysis results. Avoid rescanning the entire file separately for each symbol, token, or diagnostic.

Implemented in v0.10.0 on `TextSnapshot`. Its tree caches UTF-8, UTF-16, and line-break counts per subtree, so the line index is part of every snapshot and costs nothing extra to build. `position(at:encoding:)` and `offset(of:encoding:)` convert LSP positions in UTF-8 or UTF-16; positions inside a grapheme cluster are valid, while an offset that splits a scalar, a position between the halves of a surrogate pair, or an offset between a CR and its LF returns `nil`. As LSP specifies, a character past the end of a line means the end of its content. `location(at:)` and `offset(of:)` convert `SourceLocation`s and accept only grapheme-cluster boundaries with matching line and column, so a stale location is rejected rather than reinterpreted.

## Swift 6 Design Choices

Intertext should use mostly value types:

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

Keep the handwritten org-mode and Markdown parsers. Programming-language analysis can be delegated to external language servers through `IntertextLSP`, avoiding a separate parser implementation for every language. LSP standardizes language-service requests and responses; it does not standardize full syntax-tree export. See the [LSP overview](https://microsoft.github.io/language-server-protocol/) and [protocol specification](https://github.com/Microsoft/language-server-protocol/blob/gh-pages/_specifications/lsp/3.17/specification.md).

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

- tables (rows, rules, and cells implemented in v0.21.0; formulas, names, and IDs are not)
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
- HTML comments, as far as they carry Intertext IDs and transclusion markers (`<!-- id: … -->`, `<!-- transclude … -->`); other HTML stays raw

Front matter is a `---` delimited block at the very start of the file. Intertext parses a flat YAML subset with a hand-written parser and no dependency: top-level `key: value` pairs whose values are plain or quoted scalars. These fill `Document.metadata`, whose `[String: String]` fields match that shape. Anything else, such as nested maps, lists, or anchors, stays byte-exact in the syntax tree, is left out of `metadata`, and gets an info diagnostic. Full YAML would need a third-party library and a C dependency, which the format parsers avoid.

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
    case verbatim
    case inlineCode
    case quote
    case list(depth: Int)
    case table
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

`.quote` selects block quotes. `.verbatim` selects a plain text document's one verbatim block; a source code file is styled by `.codeBlock`. `.transclusion` selects the frame around transcluded content, by what the transclusion targets; heading anchors count as `.section`. A rule for it can set the display mode through `BlockStyle.transclusionDisplay: TransclusionDisplayMode?`, along with the frame's indent, border, and citation. A display mode written in the source overrides the rule. With no rule and no override, the display mode is `.full`. The transcluded content itself is styled by the showing document's normal rules; there are no "inside a transclusion" selectors.

Example style rule:

```swift
public struct StyleRule: Sendable, Equatable {
    public var selector: StyleSelector
    /// Every property optional: a rule sets only what it names.
    public var textStyle: TextStyleOverrides
    public var blockStyle: BlockStyleOverrides
}
```

#### Resolving overlapping rules (decided 2026-12-03)

A rule sets only the properties it names. Resolution produces a complete `TextStyle` and `BlockStyle` for every content run:

1. Start from the built-in defaults, so every property has a value.
2. Apply the `.document` rule.
3. Apply the rules for each enclosing block, outermost first: a list, then its list item's paragraph, for example.
4. Apply the rules for each enclosing inline, outermost first: emphasis, then strong inside it.

Each property takes its value from the last step that sets it, so the innermost matching rule wins. When two rules with the same selector both set a property, the one declared later wins, as in CSS. Text properties (font family, size, weight, line height, tracking) inherit through these steps. Block properties (spacing before and after, indent, border, `transclusionDisplay`) don't inherit; they come only from rules matching that block, or from the defaults.

Example: strong text inside a level-1 heading.

```text
document:    family Iowan, size 15
heading(1):  size 28, weight bold
strong:      weight heavy

result:      family Iowan (document), size 28 (heading), weight heavy (strong)
```

Rules use `TextStyleOverrides` and `BlockStyleOverrides`, where every property is optional; resolution produces the complete `TextStyle` and `BlockStyle`. Paragraph spacing is a block property and lives in `BlockStyle`'s margins. `Theme` merges rules with the same selector once, at construction, so resolution needs one lookup per element.

The core principle:

```text
Same document. Different presentations. No document rewrite required.
```

For the planned extension, verbatim text receives user-controlled typography and source-code token classifications can select theme rules. Language servers describe token roles; they must not decide fonts, colors, weight, or spacing. Analysis changes presentation annotations without rewriting source content.

## Rendering Direction

Intertext stops at the presentation snapshot. Frontends, which live outside this repository, do all layout and rendering. The boundary is:

```text
Frontend input ─→ Shared commands → editing session → source changes
                                                   ↓
                                   parsing / normalization / analysis
                                                   ↓
                         presentation snapshot: content runs, resolved
                         styles, source mappings, transclusion frames
                                                   ↓
                         Frontend layout, rendering, hit testing (outside Intertext)
```

Intertext shares document meaning, editing behavior, source mappings, and style resolution. Each frontend owns viewport geometry, wrapping, hit testing, and conversion between display coordinates and logical positions. A terminal display cell, a graphical glyph position, and a source column are different coordinates, so Intertext's APIs accept and return only logical source positions.

Key bindings, escape-sequence decoding, native input composition, clipboard access, mouse events, and accessibility belong to frontends. A frontend translates interactions into shared editing commands, consumes immutable presentation snapshots, and maps display locations back to source positions. A frontend is responsible for escaping control characters in content it displays.

Style resolution produces platform-neutral values: font family, size, weight, line height, tracking, spacing, and display modes per content run. Intertext does not convert them to `AttributedString`, `NSAttributedString`, or any toolkit's attributes; each frontend maps them onto its own text stack. Precise typography is a style-engine guarantee about the resolved values, not about how a frontend lays them out.

A frontend should avoid an `AST → HTML → WebView → CSS` route as its main architecture; it can be flexible, but it risks losing precise control over editing and layout.

## Cross-Document Links

Intertext should support links between documents, without imposing org-roam, zettelkasten, daily notes, or graph-first workflows.

The requirement is:

```text
Documents can link to other documents.
Intertext understands those links structurally.
```

This enables:

- opening linked documents
- showing backlinks
- detecting broken links
- renaming or moving documents safely

Implemented in v0.8.0, except where a section says otherwise. `Normalizer` parses each format's link syntax into a format-neutral `LinkAddress`; `IntertextIndex` resolves addresses without knowing either format; `IntertextWorkspace` generates the edits that need format knowledge.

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

Both carriers are parsed as of v0.7.0. The parsers keep them byte-exact; `Normalizer` puts the ID in `Document.id` and the other entries in `Document.metadata`, with lowercased keys and the later entry winning.

A valid ID is a non-empty string of printable characters with no whitespace, no `[`, `]`, `<`, or `>`, and no `-->`. These limits let every carrier hold it unescaped: org drawer values, `#+ATTR_INTERTEXT:`, front matter, HTML comments, and `id:` link destinations. Intertext generates new IDs as UUIDs.

When the index finds a document without an ID, it generates one and emits an edit that inserts it. Intertext is headless and never writes files; the caller applies the edit as routine maintenance. The edit is a transaction against the document's current revision, so an open document receives it through its editing session like any other change. Until the edit is applied, the index uses the generated ID.

An ID that is present but unusable gets an error diagnostic, and Intertext emits no edit for that file. That covers a value outside the character set, a front matter `id` whose value isn't a scalar, and a repeated `id` key or `:ID:` property. Until someone repairs it, the document has no ID: path links to it still work, and `id:` links can't reach it.

Two documents with the same ID, usually after a file was copied, each get a warning diagnostic, and `id:` links to that ID resolve as `ambiguousID`. Intertext reassigns neither ID, because it can't tell which file is the copy. The index keeps both files as separate entries (see [Document index](#document-index)).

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

Unlike document IDs, heading IDs are assigned on demand. Intertext adds one only when a caller asks it to create a link or transclusion to that heading, the way org's `org-id-get-create` does when storing a link. Giving every heading an ID would put a drawer or comment under every heading in every file. The new ID is a UUID. When the link and the heading are in different documents, the ID insertion and the link form one atomic change across both documents: both are checked against their documents' revisions, both apply or neither does, and undo reverts them together (see Milestone 3).

A heading keeps its ID when it moves to another document, and `id:` links follow it: the index re-resolves them to the heading's new document. A heading without an ID can still be linked by anchor. Anchor links name a heading by title or slug, so renaming the heading breaks them, and they show up in the broken-link report. That is intended, since an anchor is a name, not an identity.

Both carriers are parsed as of v0.7.0, and `Normalizer` fills `Heading.id`. An org heading owns its planning line and property drawer in the syntax tree, so its `fullSpan` covers them. The Markdown comment is recognized on ATX headings; setext headings aren't parsed yet, so their comment waits for setext parsing.

### Workspace roots

A root is a name the caller chooses, such as `notes`. Intertext never sees where a root lives on disk; the caller maps each `FileKey` to a file. The index identifies each file by a `FileKey`: its root name plus its root-relative path. A file's `DocumentID`, if it has a usable one, is separate and has no root component. Keeping the two apart lets the index hold two files that claim the same ID, and files that have no ID at all.

```swift
public struct FileKey: Sendable, Hashable {
    public var root: String
    public var path: String
}

/// A resolved document: the file it lives in, and its ID if it has a usable one.
public struct DocumentRef: Sendable, Hashable {
    public var file: FileKey
    public var id: DocumentID?
}
```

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
- the extension must be written; Intertext does not try `.org` or `.md`
- a path resolves only inside the linking document's root; one that leaves the root is unresolved with reason `outsideRoot`

`id:` links resolve across all roots. They are the only way to link into another root. There is no root-qualified path syntax, because other org and Markdown tools would not understand it.

An org link without a type counts as a path only when it starts with `/`, `./`, or `../`, as in org itself. Otherwise org treats `[[design.org]]` as a search inside the current document, and so does Intertext (see the anchor rules below).

Anchors select a heading or a named block inside the target document:

- Markdown `design.md#typography` matches a heading's GitHub-style slug: the heading's plain text, lowercased, keeping only Unicode letters, marks, numbers, spaces, `-`, and `_`, with each space replaced by `-`. Punctuation and emoji are dropped. A heading whose slug is already taken gets `-1`, `-2`, and so on, skipping suffixed slugs that another heading already has, in document order, as on GitHub (`HeadingSlug`)
- org `[[file:design.org::*Typography]]` matches a heading title exactly
- org `[[file:design.org::#typography]]` matches a heading's `CUSTOM_ID` property
- org `[[file:design.org::style-rules]]` matches a block's `#+NAME:` keyword

An anchor without a path searches the linking document itself: Markdown `[Rules](#typography)`, and org `[[*Typography]]`, `[[#typography]]`, or `[[style-rules]]`. org's `#+NAME:` is a local, human-chosen label, often also used by Babel to refer to tables and source blocks. It is separate from the global fragment ID (see [Fragment ID syntax](#fragment-id-syntax)), and a block can have both.

When several headings or blocks match, the first in document order wins, as in org. If the document resolves but nothing matches the anchor, the link is unresolved with reason `anchorNotFound`; Intertext doesn't fall back to org's plain-text search. A matching anchor resolves to `.anchor(document, anchor)`, where `anchor` records which kind matched (see [Link model](#link-model)). The index also records the matched node's source span at the revision it indexed, so navigation and transclusion find the same node without matching again. Like heading titles, a renamed `#+NAME:` breaks the anchor links that use it. An `id:` link that names a heading resolves to `.section(document, HeadingID)` (see [Heading identity](#heading-identity)).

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
    public var source: FileKey
    /// How the link was written, kept so rename and move can rewrite it.
    public var address: LinkAddress
    /// The destination exactly as written; a rewrite keeps its prefix and anchor.
    public var rawDestination: String
    public var target: LinkTarget
    public var kind: LinkKind
    public var label: String?
    /// The whole link.
    public var span: SourceSpan?
    /// Only the destination bytes, which a rewrite replaces.
    public var destinationSpan: SourceSpan
    /// The matched heading or block, for `.section` and `.anchor` targets.
    public var targetSpan: SourceSpan?
}

/// In IntertextCore, set on `Link.address` by the Normalizer.
public enum LinkAddress: Sendable, Hashable {
    case path(String, anchor: Anchor?)
    case id(String)
    case anchor(Anchor)
    case url(String)
}

public enum Anchor: Sendable, Hashable {
    case slug(String)
    case headingTitle(String)
    case customID(String)
    case name(String)
}

public enum LinkKind: Sendable, Equatable {
    case link
    case transclusion
}

public enum LinkTarget: Sendable, Equatable {
    case document(DocumentRef)
    /// A heading with a stable ID; the document is where it currently lives.
    case section(DocumentRef, HeadingID)
    /// A heading named by slug, title, or CUSTOM_ID, or an org block named by #+NAME.
    case anchor(DocumentRef, Anchor)
    case fragment(DocumentRef, FragmentID)
    case url(URL)
    case unresolved(UnresolvedReason)
}

public enum UnresolvedReason: Sendable, Equatable {
    case notFound
    case ambiguousID
    case anchorNotFound
    case outsideRoot
    /// A URL address that Foundation can't parse.
    case invalidURL
}
```

`LinkAddress` and `Anchor` live in `IntertextCore`, because the `Normalizer` produces them along with `Link.destinationSpan`. Only links with both are indexed; hand-built links without them can't be resolved or rewritten. An unresolved target carries only its reason; the link keeps its address and raw destination.

Links and transclusions share this one target type. It lives in `IntertextIndex`, and `HeadingID` and `FragmentID` move there from `IntertextReferences`. `ReferenceTarget` goes away; `Transclusion` uses `LinkTarget`. The current `path` case goes away too, since a path either resolves to a document or ends up unresolved. `FragmentID` stays reserved for regions that aren't headings, such as paragraphs, list items, and code ranges. This broke the public API, which is acceptable before 1.0; it shipped as a MINOR version bump in v0.8.0.

### Document index

```swift
public struct DocumentIndex: Sendable, Equatable {
    public mutating func update(file: FileKey, document: Document)
    public mutating func remove(file: FileKey)
    public func resolve(_ address: LinkAddress, from source: FileKey) -> (target: LinkTarget, span: SourceSpan?)
    public func links(from file: FileKey) -> [DocumentLink]
    public func backlinks(to file: FileKey) -> [DocumentLink]
    public var brokenLinks: [DocumentLink]
    public func files(claimingID id: String) -> [FileKey]
    public func diagnostics(for file: FileKey) -> [Diagnostic]
}
```

Internally it keeps every claim on each ID (a claim count above one means `ambiguousID`), and every link three ways: by source file, by its resolved target's file, and by the name it depends on (`AddressKey`: a resolved file or a raw ID).

The index updates one document at a time. An update replaces that document's outgoing links, then re-resolves every link whose address key the update changed: the document's own path, and any document, heading, or fragment ID it gained or lost. `linksByAddress` finds those links directly, whether they were resolved or broken before. So an update costs time proportional to the document's own links plus the links that address what changed, not to the workspace. Adding a duplicate ID, for example, turns the resolved links to that ID into `ambiguousID`, and removing it restores them. A full rebuild runs the same update for every document. A property test checks that any sequence of updates and removals equals a full rebuild over the final files. Duplicate claims produce a warning in `diagnostics(for:)`.

Backlinks are a single lookup by the target's file. Backlinks to a heading are the links that carry its `HeadingID`, plus `.anchor` links that currently match it. The broken-link report is every link whose target is `.unresolved`.

### Rename and move

A rename or move changes a document's path, not its ID, so `id:` links keep working. Intertext is headless: it can't ask anyone, so it computes a move plan and the caller decides which edits to apply. The plan contains:

- rewrites of path links in other documents to the moved document's new location
- rewrites of the moved document's own relative links, since it now resolves them against a different directory
- for links a path can't express after the move, such as a move into another root: a conversion to an `id:` link, plus an ID insertion if the moved document or the linked heading or fragment has no ID yet

Every update is labeled with its reason (`rewritePath`, `convertToID`, `anchorCannotFollow`, `noUsableID`). The ID insertions that conversions rely on are collected once per file in `MovePlan.idInsertions`, so applying several conversions never inserts the same ID twice; a conversion's insertion must be applied with or before it. Since v0.11.0 a host can apply them together as one change set: `EditingSession.apply` takes one `Transaction` per file, with `TextReplacement(_:)` converting each `SourceEdit`. For each affected link, the plan also states what it would resolve to if its edit is not applied.

Since v0.9.0, a path link with an anchor follows a move across roots too: it becomes an `id:` link to the heading or block the anchor matched, which gets a new ID if it has none. Each element gets one ID however many links need it. Only an anchor that matches nothing gets `anchorCannotFollow`.

General text and source files participate in indexing through the same shared source-document model (implemented in v0.13.0). Their identity is opt-in: a supported language can carry a `intertext-id:` marker in a line comment, such as `// intertext-id: 3f2a…` or `# intertext-id: 3f2a…`, on the first line or after a shebang or encoding line. Intertext knows the comment syntax of common languages, and the caller can add more. Intertext never inserts this marker automatically; it adds one only when a caller asks to create an `id:` link to the file. Plain text, and languages without a known comment syntax, have no ID: they are indexed by `FileKey`, path links reach them, and moves are handled by path rewrites. Do not infer document links from arbitrary text or treat programming-language symbol references as Markdown/org links. Richer code navigation can later use additional LSP capabilities and its own normalized relationships.

How it works since v0.13.0:

- `LanguageTable` lists the built-in languages with their language-server identifiers, file extensions, whole file names such as `Makefile`, and comment syntax, plus the plain text extensions (`.txt`, `.text`). A caller appends entries; the last match wins. A comment syntax is a prefix with an optional suffix, so languages with only block comments, such as CSS (`/* intertext-id: … */`) and HTML (`<!-- intertext-id: … -->`), can carry a marker on one line. JSON has no comments and no ID.
- `CodeHeader` reads only the first three lines. The marker is the first line, or follows a shebang (`#!`), an encoding declaration, or a shebang and then an encoding declaration. An encoding declaration is a comment containing `coding:` or `coding=` (Python, Ruby, Emacs, Vim), an XML declaration, or a CSS `@charset` rule. A marker anywhere else is ordinary code. An unusable marker value gets an error diagnostic, as other ID carriers do.
- `Workspace.update(file:source:)` reads `.org` and Markdown files as before, a file the language table recognizes as code, and a plain text extension as text. Anything else still throws `unsupportedFormat`. Text and code files get no provisional ID and no entry in `idInsertions`.
- `createLink(to: .document(file), …)` on a code file without a marker returns the marker insertion with the link, after the shebang and encoding lines and with the file's own line terminator; a move across roots does the same through `MovePlan.idInsertions`. Plain text, code without comment syntax, and a file with an unusable marker get no `id:` link. Links can only be inserted into org and Markdown files.

## Referenceable Fragments and Transclusion

Intertext should distinguish:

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

Implemented in v0.9.0, except where a section says otherwise. Tables and block quotes can't be fragments until their parsers exist.

### What a fragment is

A fragment is one whole block: a paragraph, a list, a list item, a code block, a table, or a block quote. The first release supports paragraphs, lists, list items, and code blocks. Tables and block quotes become addressable once their parsers exist; today both fall back to raw blocks. Headings are not fragments; they have their own identity (see [Heading identity](#heading-identity)). Ranges smaller than a block, such as a single sentence, are not fragments. Their boundaries move with every edit, and keeping them stable needs the reconciliation policy described below for code.

Fragments use the same ID namespace as documents and headings, so `id:` links and transclusions reach them the same way. The same rules apply as for headings:

- IDs are assigned on demand, when a caller asks Intertext to create a link or transclusion to the block; across documents this is one atomic change, as for headings
- the ID moves with the block, also into another document, and `id:` links follow it
- a duplicate ID anywhere in the namespace resolves as `ambiguousID`

### Fragment ID syntax

org keeps a fragment ID in an `#+ATTR_INTERTEXT:` affiliated keyword on the line above the element. Affiliated keywords are standard org syntax: they attach to the next element, and exporters for other backends ignore them. The block's own content stays untouched.

```org
#+ATTR_INTERTEXT: :id 5d1e8a2c-6f3b-4a7d-8e9c-1b2a3c4d5e6f
Typography rules belong to the style engine, not the parser.

#+ATTR_INTERTEXT: :id 9b3f0c7a-2d4e-4f6a-8b1c-3e5d7f9a0b2c
#+BEGIN_SRC swift
let x = 1
#+END_SRC
```

org doesn't allow affiliated keywords on individual list items, so org list items are not addressable on their own. A whole org list is.

An org block can also carry a `#+NAME:` label. That label is a local anchor, reached with `[[file:design.org::style-rules]]` (see [Link syntax and resolution](#link-syntax-and-resolution)); the `:id` is the global identity. A block can have both, and transclusions can use either.

Markdown uses the same `<!-- id: … -->` comment as headings:

- inside a paragraph's text, anywhere and usually at the end of its last line; it identifies that paragraph and moves with it. Spaces before it are dropped with it. A line starting with `<!--` is an HTML block in CommonMark, so the comment can't start the paragraph
- inside a list item's own text, usually at the end of its first line; it identifies the whole list item, including its sublists. Paragraphs inside list items are not addressable on their own
- on its own line directly above a block, with no blank line between, indented at most 3 spaces; this is the form for fenced code and whole top-level lists, whose content can't hold the comment. A comment line followed by a blank line, a heading, or anything else that can't carry an ID gets a warning and is ignored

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

org uses the `#+TRANSCLUDE:` keyword of the org-transclusion package, which does the same job in Emacs. Intertext files then work in org-transclusion setups, and org-transclusion files work in Intertext. Other org tools ignore the keyword line.

```org
#+TRANSCLUDE: [[id:5d1e8a2c-6f3b-4a7d-8e9c-1b2a3c4d5e6f][Typography rule]]
#+TRANSCLUDE: [[file:design.org::*Typography]] :only-contents :lines 3-5
```

Markdown writes a transclusion as a paragraph that holds one link followed by a `<!-- transclude -->` comment. GitHub and other renderers show a working link, so the file still reads correctly outside Intertext.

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
| display mode | `:intertext-display inline`, `block-quote`, `excerpt 200`, or `full` | `<!-- transclude inline -->`, `block-quote`, `excerpt 200`, or `full` |
| omit the target heading's own line | `:only-contents` | `<!-- transclude only-contents -->` |
| restrict to lines of the transcluded content | `:lines 3-5` | `<!-- transclude lines 3-5 -->` |

Intertext applies the options in a fixed order: take the target's content (for a heading, its subtree), drop the heading line if `only-contents` is set, keep the requested `lines` of what remains, then expand nested transclusions and apply the display mode. An excerpt's length counts grapheme clusters of the visible text after expansion, and nested transclusions it doesn't get to aren't expanded. Code and verbatim text are cut only at line ends, so the line that uses up the length stays whole. A table ends in the cell where the length is used up; the cells after it in that row stay, empty, and later rows are left out.

`:only-contents` and `:lines` keep their org-transclusion meaning. The display option carries a `intertext-` prefix in org so it can't collide with a future org-transclusion option. Intertext keeps other org-transclusion options in the syntax tree and ignores them.

### Transclusion behaviour

Transclusions are always live. The file stores only the reference, and Intertext renders the target's current content every time. Intertext extracts the content from the target's authoritative source range, so code indentation and line layout survive, and styles it with the theme of the document that shows the transclusion. A transclusion whose target doesn't resolve renders as a broken reference with its unresolved reason. Intertext keeps no copy of transcluded content, neither in the file nor in the index.

A rendered transclusion is read-only. Editing transcluded text means editing the source document directly; edits never pass through a transclusion. In the presentation model, transcluded content is generated content with no source mapping in the transcluding document (see Milestone 4).

Transclusions inside transcluded content expand too, up to a fixed depth that the caller can configure. Past that depth, or when Intertext detects a cycle (A transcludes B, which transcludes A), the inner transclusion renders as a plain link and gets a warning diagnostic. Cycle detection tracks the targets on the current expansion path: documents, headings, and fragments. Transcluding two different fragments of the same document is not a cycle.

Transclusions count as references to their target. They appear in backlinks next to links, marked as transclusions.

### Transclusion model

`TransclusionDisplayMode`, `TransclusionSelection`, and `TransclusionBlock` live in `IntertextCore`, because `Block.transclusion` holds a transclusion as it is written. `Transclusion` in `IntertextReferences` is a resolved one.

```swift
/// IntertextCore: a transclusion as written.
public struct TransclusionBlock: Sendable, Equatable {
    public var link: Link
    /// `nil` lets the style engine decide.
    public var displayMode: TransclusionDisplayMode?
    public var selection: TransclusionSelection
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
    /// `nil` keeps only the first block.
    case excerpt(maxLength: Int?)
    case full
}

/// IntertextReferences: a resolved transclusion.
public struct Transclusion: Sendable, Equatable {
    public var target: LinkTarget
    public var displayMode: TransclusionDisplayMode?
    public var selection: TransclusionSelection
    public var citation: CitationStyle?
    public var span: SourceSpan?
}
```

Transclusions and links share `LinkTarget` (see [Link model](#link-model)). The index records a transclusion as a `DocumentLink` with `kind: .transclusion`, so backlinks tell them apart.

"Transclusion" is the name for this feature, matching org's `#+TRANSCLUDE:` keyword. "Quote" means only the block quote construct (Markdown `>`, org `#+BEGIN_QUOTE`, `Block.quote`, `StyleSelector.quote`).

### Expansion and link creation

`Workspace.expand(_:in:depthLimit:displayMode:)` (since v0.9.0) returns a `TransclusionExpansion`: the target, a `TransclusionStatus` (`expanded`, `unresolved(reason)`, `externalURL`, `cycle`, `depthLimit`), the display mode, the selected content as blocks, and one nested expansion per transclusion in that content. It takes the target's source range, applies the selection to the source lines, and parses the result in the target's format, so code layout survives exactly; spans inside are relative to the selected text. A heading's content is its subtree, up to the next heading at the same or a higher level. The caller passes the display mode for each transclusion, by default the source's or `.full`, so a frontend can plug in the style engine's resolved mode. `Theme.resolve(_:targetKind:)` takes the target kind the same way; by default it is the kind the link syntax spells, and `id:` links count as documents unless the caller knows better.

`Workspace.createLink(to:in:at:label:kind:)` returns the edits that insert a link or transclusion to a `LinkDestination`: a document, an element (heading, paragraph, list, or code block), or a list item. A list with one item has the same span as that item, so items are named separately. A target without an ID gets one: a heading in org a drawer `:ID:` (after its planning line), in Markdown a trailing comment; an org block an `#+ATTR_INTERTEXT:` line directly above it; a Markdown paragraph or list item a comment at the end of its first or last line; a Markdown code block or top-level list an ID line above it. org list items, and blocks nested inside list items, can't take one.

### Code and verbatim text

For the planned extension, verbatim text ranges and LSP symbol regions can also be referenced or transcluded. Extract transcluded content from authoritative source ranges so code indentation and line layout survive. The [LSP document symbol model](https://github.com/microsoft/language-server-protocol/blob/gh-pages/_specifications/lsp/3.18/language/documentSymbol.md) supplies declaration and selection ranges, but neither ranges nor symbol names guarantee durable identity across edits.

Keep temporary navigation locations separate from persistent `FragmentID` values. Durable code-fragment references need an identity and reconciliation policy before automatic updates can be promised; moved, renamed, or deleted symbols must not silently retarget a transclusion. A whole code block with a fragment ID is an ordinary fragment and needs none of this.

This gives Intertext some Roam-like reuse capability without making block references the foundation of the editor.

## Comparison to Roam-like Systems

Intertext can support Roam-like features, but it should not be designed as a Roam clone.

Roam-style systems are typically:

```text
graph-first outliners
```

Intertext should be:

```text
structured-document-first, typography-aware, source-preserving
```

Roam-like features that Intertext may support later:

- backlinks
- linked references
- unlinked mentions, as a search for a document's title in other documents' text; results are never stored as links, never appear in backlinks, and never count as broken links
- referenceable fragments
- transclusion
- document graph navigation
- search-based query views

But Intertext should avoid making "everything is a block" the core model.

## Product Identity

Intertext is best described as:

> A Swift 6 structured-document engine for org-mode and Markdown, with loss-preserving parsing, normalized semantics, precise typography, cross-document linking, referenceable fragments, and transclusion.

The planned general-text and source-code extension broadens the input formats while retaining that identity. Verbatim source and optional LSP annotations make code navigable and referenceable without requiring Intertext to implement compiler semantics for every language.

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

Intertext should not initially try to be:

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

Intertext has two roadmap tracks (decided 2026-12-03):

- **Engine track:** Phases 1 to 6 below, the document model, parsers, styles, index, and transclusion. None of it needs the editor. It goes first, starting with Phase 4, because typography is the core concern and Milestone 4 needs style resolution.
- **Editor track:** the milestones in [Shared Editor Implementation Plan](#shared-editor-implementation-plan), which replace Phase 7. They follow the engine track; Milestone 1 (Linux) is postponed. Milestone 7 joins the tracks by connecting the index and transclusion services to live editing sessions and the host.

Each phase states its status as of 2026-12-03. The actionable order, tasks, and done criteria for both tracks are in [implementation_plan.md](implementation_plan.md).

### Phase 1: Core model

Status: done. Since v0.7.0, org keywords and file-level properties, and Markdown front matter, fill `Metadata`. Since v0.18.0, `Metadata.tags` merges every org `#+FILETAGS:` line and splits a Markdown front matter `tags` entry on commas, and `Document.plainText` and the public `[Inline].plainText` give the reader's text.

- `SourceLocation`
- `SourceSpan`
- `Document`
- `Block`
- `Inline`
- basic metadata
- basic diagnostics

### Phase 2: Minimal parsers

Status: done. Lists, emphasis, and inline code were added beyond this list. Since v0.17.0, list items carry checkboxes (org `[ ]`, `[X]`, `[x]`, `[-]`; GitHub task lists `[ ]`, `[x]`), and org headings and list items carry statistics cookies (`[/]`, `[n/m]`, `[%]`, `[n%]`) as their first or last word, both outside the text; see [Phase L](implementation_plan.md#phase-l-checkboxes-and-progress-cookies).

- org headings
- org paragraphs
- org links
- org source blocks
- Markdown headings
- Markdown paragraphs
- Markdown links
- Markdown fenced code blocks

### Phase 3: Normalization

Status: done for every construct the parsers handle. Source spans survive on blocks (headings, paragraphs, lists, list items, code blocks, raw blocks, thematic breaks) and on links, images, line breaks, and raw inlines. Text runs, emphasis, strong, underline, strikethrough, and inline code have no spans of their own; Since v0.12.0 `NormalizationResult.origins` maps their text back to the source.

- convert org syntax tree to Intertext semantic AST
- convert Markdown syntax tree to Intertext semantic AST
- preserve source spans
- preserve raw nodes where needed

### Phase 4: Style engine

Status: implemented in v0.6.0; since v0.19.0 text styles also carry `numberStyle` and `ligatures`, which inherit, and block styles `alignment` and `hyphenation`, which don't (see [Phase N](implementation_plan.md#phase-n-typography-properties)); since v0.20.0 text styles carry `italic`, `underline`, and `strikethrough`, which inherit (see [Phase O](implementation_plan.md#phase-o-emphasis-properties)). `Theme.resolve(_:)` produces a `StyledDocument` that mirrors the `Document` node for node and holds styles only; callers walk both trees together. `.orgTodoKeyword` and `.orgPropertyDrawer` have no document node yet, so no rule can match them.

- style selectors
- text styles
- block styles
- style resolution into platform-neutral resolved style values per content run (no `AttributedString` or toolkit conversion; see [Rendering Direction](#rendering-direction))

### Phase 5: Document index

Status: done in v0.8.0. Parser prerequisites landed in v0.7.0; the index, link resolution, ID-insertion edits, and move plans in v0.8.0 (see [Cross-Document Links](#cross-document-links)). Text and code files wait for the planned extension.

- org property drawers (file and heading level), Markdown front matter, and Markdown heading ID comments, needed for stable IDs
- org `#+NAME:` keywords, needed for named-block anchors
- stable document IDs, with ID-insertion edits for documents that lack one
- heading IDs in the shared namespace, assigned when Intertext creates a link to the heading
- workspace roots and path, `id:`, and anchor resolution
- document summaries
- outgoing links
- backlinks
- broken links, with an unresolved reason
- link-rewriting edits for rename and move

### Phase 6: References and transclusion

Status: done in v0.9.0 for paragraphs, lists, list items, and code blocks (see [Referenceable Fragments and Transclusion](#referenceable-fragments-and-transclusion)). Tables and block quotes wait for their parsers.

- fragment IDs: org `#+ATTR_INTERTEXT: :id`, Markdown `<!-- id: … -->`, stored as `id` on paragraphs, lists, list items, and code blocks; tables and block quotes follow their parsers
- `#+TRANSCLUDE:` and Markdown `<!-- transclude -->` parsing, with display and selection options
- transclusion resolution, live rendering from source ranges, and broken-reference reporting
- nested transclusion expansion with a depth limit and cycle detection
- transclusions in backlinks via `LinkKind`

### Phase 7: Editor integration

Status: replaced by the editor track, Milestones 2 to 8 in [Shared Editor Implementation Plan](#shared-editor-implementation-plan). They cover the editing model, selection mapping, source-to-AST synchronization, incremental parsing, and the presentation snapshots frontends render. `EditorModel` currently holds data; it does not implement these editing capabilities.

### Planned extension: General text and source code

This list outlines the extension's capabilities, not its order. The milestones set the order: shared source documents and position maps arrive with Milestone 2, and the LSP module with Milestone 6:

1. Introduce shared source documents with exact text, identity, URI, and revision; add verbatim text and whole-file code projections.
2. Add reusable source-position maps and revision-associated annotation models.
3. Implement the optional `IntertextLSP` module with document synchronization, symbols, semantic tokens, and diagnostics.
4. Connect available analysis to typography, indexing, and temporary referenceable regions. Define durable fragment reconciliation before supporting persistent symbol transclusions across revisions.

Status: steps 1 and 2 are done in v0.13.0 (Phase H of the implementation plan), with the opt-in identity from [Rename and move](#rename-and-move). Text and code projections, whole-file presentation, and revision-bound annotation models exist; step 3, the LSP module, is optional and not started.

Each new source target needs a matching test target under the existing coverage gate. Acceptance scenarios include:

- exact source round trips for empty files, tabs, blank lines, trailing spaces, mixed line endings, and missing final newlines
- general text containing org/Markdown markers remains verbatim
- Unicode and line-ending position conversions, including external ranges within grapheme clusters
- full and incremental synchronization, delayed responses, revision invalidation, and server restart
- unsupported capabilities, flat and hierarchical symbols, partial token coverage, malformed code, and server failure
- transclusion extraction preserves code layout and stale symbol ranges do not become current reference targets

Use deterministic fake-server tests for protocol and lifecycle behavior, complemented by integration checks against a configured real server. The extension does not change the existing org-mode and Markdown parsing contracts.

## Shared Editor Implementation Plan

This plan delivers a reusable, headless editing engine. Terminal and graphical frontends are out of scope (see [Overview](#overview)). Swift remains the proposed implementation language. These are planned deliverables, not claims of current support.

### Platform scope (decided 2026-12-03)

Linux and Windows are postponed. macOS is the only target platform until the typography requirements are met there. The maintainer doubts those requirements can be met easily on other platforms' text stacks, so proving them on macOS comes before any portability work. Dropping the frontends later the same day did not reopen this; it is to be revisited later.

What this means for the plan:

- Milestone 1 (Linux compatibility) is postponed. Delivery starts with Milestone 2.
- Milestone 5 (frontend proofs) is removed, because Intertext has no frontends.
- The transport evaluation is postponed, and the engine runs in-process. See [Process boundary and future network transport](#process-boundary-and-future-network-transport).
- The engine stays portable at low cost. Engine targets (`IntertextCore`, the format parsers, `IntertextNormalize`, `IntertextStyle`, `IntertextIndex`, `IntertextReferences`, `IntertextEditor`, and the proposed shared targets) use only the Swift standard library and Foundation. Intertext contains no AppKit, TextKit, or Core Text code at all; those belong to frontends. There is no Linux CI, so nothing enforces this beyond review.
- The Linux and Windows material below, and in `Docs/editor_foundation_handoff.md`, stays as the starting point for when the work resumes. It doesn't describe current plans.

Future cross-machine frontend/backend communication must remain possible. End-to-end editing latency, tail latency, CPU, and memory use drive transport selection; a library's maximum message throughput is not sufficient evidence of editor performance. Local delivery comes first, but session interfaces must be asynchronous and serializable from the outset.

### Language and platform direction

Postponed together with Linux and Windows (see [Platform scope](#platform-scope-decided-2026-12-03)); kept for when that work resumes.

Swift is supported on Linux with official toolchains and containers, [Swift Package Manager](https://www.swift.org/install/linux/), [Foundation](https://github.com/swiftlang/swift-corelibs-foundation), and [Swift Testing](https://github.com/swiftlang/swift-testing). Intertext's current source targets do not import UI frameworks. The manifest's `.macOS(.v14)` entry sets the Apple deployment minimum; it does not itself prohibit Linux builds. Linux compatibility must nevertheless be established by compiling and running the actual package and tests there.

| Language | Assessment for Intertext |
|---|---|
| Swift | Proposed default: preserve existing parsers, models, and tests; validate Linux behavior and distribution first. |
| Rust | Strong alternative if measured portability, deployment, or integration requirements justify a rewrite. Its ownership system provides compile-time memory-management checks; the existing Swift implementation would need porting, and a Swift graphical frontend would need an interoperability boundary. |
| C++ | Consider when integration with a particular C++ UI or library stack becomes decisive. A rewrite introduces new ownership, Unicode, build, and API-design work; Linux support alone does not justify it. |
| C | Useful for narrow platform interfaces and an eventual foreign-function interface. A full engine rewrite would require explicit memory ownership and replacements for Swift's value models and Unicode operations. |

These are project tradeoffs, not comparative performance results. See [Rust ownership](https://doc.rust-lang.org/book/ch04-01-what-is-ownership.html), [Rust FFI](https://doc.rust-lang.org/nomicon/ffi.html), and [Swift C/C++ interoperability](https://www.swift.org/documentation/cxx-interop/). A native dependency can be isolated behind an adapter without migrating the engine.

Use native Linux builds for initial validation. The [Swift Static Linux SDK](https://www.swift.org/documentation/articles/static-linux-getting-started.html) is a later executable-distribution option: it requires a matching open-source toolchain and statically available dependencies, and does not support dynamic loading. Do not assume it solves packaging of a graphical toolkit or every Foundation/process API. Language-server executables remain separately configured dependencies.

### Module and ownership boundaries

- `IntertextCore`: format-neutral source identity, revisions, byte ranges, annotations, and semantic document values; no frontend or LSP process dependency.
- `IntertextText` (since v0.10.0): indexed editable text storage, immutable snapshots, and coordinate conversion; depends only on `IntertextCore`.
- `IntertextCode` (since v0.13.0): recognized languages, comment syntax, and the `intertext-id:` marker of source code files; depends only on `IntertextCore`. The annotation models it doesn't need live in `IntertextCore`, as this list asks, so an LSP module can produce them without depending on code-file identity.
- `IntertextNormalize`: retain existing normalization and produce source mappings alongside semantic projections. Parser adapters stay in the format modules or integration layer.
- `IntertextStyle`: resolve user rules into platform-neutral resolved styles. Mapping them to terminal attributes or a graphical text stack is the frontend's job.
- `IntertextPresentation` (since v0.12.0): the analysis adapter, content runs, decorations, and source-to-presentation mappings, with no terminal or graphical geometry. It depends on `IntertextCore`, `IntertextText`, and `IntertextStyle`, and on the format parsers, `IntertextNormalize`, and `IntertextCode`, which the adapter runs.
- `IntertextEditor`: coordinate editing sessions, commands, history, and view state above text storage and presentation; consume format analysis through an explicit adapter contract. Preserve `EditorModel` as a compatible data projection during migration. Since v0.11.0 it depends on `IntertextText` and holds `EditingSession`.
- `IntertextHost` (since v0.14.0): the live workspace and the host contract; the only module that depends on both `IntertextWorkspace` and `IntertextEditor`.
- `IntertextIndex` / `IntertextReferences`: consume current analysis for indexing, resolution, and reference updates. Proposed `IntertextLSP` remains optional and supplies annotations through the same analysis boundary.
- Frontends live in separate projects outside this repository. Each owns its event loop, platform resources, layout, and rendering.

A document session owns authoritative text, history, and the current revision. Each attached view owns its logical selections, folds, and presentation mode; viewport geometry belongs to the frontend. Serialize document mutations through one session owner; send immutable `Sendable` snapshots to background analysis and frontends. Main-thread isolation is the frontend's concern; don't apply `@MainActor` to the engine.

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

Acceptance: existing tests pass on both operating systems, coverage is reported for the correct binaries, and a minimal Linux executable links and consumes Intertext. Cross-compilation alone is insufficient evidence of runtime support.

### Milestone 2: Source storage and coordinate maps

- Add shared source documents containing exact text, URI, format/language identity, and revision. Support verbatim general text and standalone code without requiring a language server.
- Implement indexed storage behind a value-oriented snapshot API. Use a balanced piece tree with retained source chunks and cached UTF-8, UTF-16, and line metrics so edits and snapshots avoid copying the complete document. Account for CRLF and Unicode boundaries across pieces; use a simple string model as the test oracle.
- Expose snapshot range reads, line lookup, and atomic range replacements. Source byte offsets are authoritative. Provide checked conversions for source locations and LSP UTF-8/UTF-16 positions, including scalar boundaries within a grapheme cluster.
- Preserve existing line terminators and choose the document's first terminator for newly inserted line breaks, defaulting to LF when none exists. Keep grapheme boundaries for user-facing caret movement distinct from external analysis ranges.

Acceptance: randomized edits match the string oracle; snapshots remain unchanged after subsequent edits; empty files, CRLF splits, non-ASCII text, and missing final newlines round-trip exactly. Benchmark localized edits and range lookup on 100 KiB, 1 MiB, and 10 MiB fixtures, including a long-line fixture.

The storage approach follows the indexed-chunk rationale in [VS Code's text-buffer implementation](https://code.visualstudio.com/blogs/2018/03/23/text-buffer-reimplementation); its reported performance is not evidence of Swift performance. Validate Intertext's own implementation and snapshot costs.

Status: done in v0.10.0, in the new `IntertextText` target, except verbatim text and code projections, which are [Phase H](implementation_plan.md#phase-h-text-and-code-documents). The tree is a persistent AVL tree of chunks of about 2 KiB, balanced with join-based operations. It differs from VS Code's piece table in one way: an edit rewrites the chunks on both sides of its range together with the new text, instead of keeping pieces that point into an append buffer. That keeps chunks from fragmenting under typing and keeps every node immutable, so snapshots can cross threads without locks. An edit costs O(log n) plus at most a few chunks of copying. Benchmark results are recorded in [the implementation plan](implementation_plan.md#phase-e-source-storage).

### Milestone 3: Transactions, history, and view state

- Define shared insert/delete/replace, selection, movement, undo, and redo commands. Key bindings remain outside the engine. Screen-relative movements are resolved by the frontend's layout into logical positions before updating selection.
- Validate transactions against an expected source revision. Apply non-overlapping edits atomically, reject invalid ranges or stale revisions without partial changes, and emit a change set with the new revision and affected ranges.
- Group undo using explicit command/typing/composition boundaries. Treat a committed input composition as one history action; canceling composition restores the pre-composition state. Native marked-text presentation stays in the graphical adapter.
- Bound retained history through a configurable budget and release source chunks no longer referenced by live snapshots or history. Test history eviction without invalidating current text or snapshots.
- Track selections as anchor/head positions with insertion affinity and transform them through edits. Maintain independent view states over one document. Collapsing deletions move affected anchors to the replacement boundary; generated transclusions are read-only and navigate to their source.
- Support atomic change sets across documents: each transaction is checked against its own document's revision, the set applies all-or-nothing, and undo reverts it as one action in every affected document. Link creation and move plans need this when they insert an ID into a second document.

Acceptance: command replay produces identical source and history regardless of input adapter; undo/redo restores exact text; selection transforms work across insertions and deletions; two views retain independent logical selections across the same edits; an atomic change set across two documents applies and undoes as one, and a stale revision in either rejects both. Viewport state belongs to frontends and is not tested here.

Status: done in v0.11.0, in `IntertextEditor`, except read-only transcluded content, which needs Milestone 4's presentation mapping. What was built:

- `EditingSession` is a `Sendable` value that owns the open `SourceDocument`s, the views, and the history; a host keeps it in one place and serializes calls. `perform(_:in:)` runs an `EditCommand` in a view, `apply(_:)` runs a change set, and both return `DocumentChange`s with the previous and new revision and the replacements in the previous revision's coordinates.
- A change set is a list of `Transaction`s, each naming one document, its expected revision, and `TextReplacement`s (UTF-8 range and text) in that revision's coordinates, in any order and not overlapping. Every revision and range is checked before anything changes. Revisions are never used twice in a session (since v0.22.0): a document opens past every revision a closed one had, so work for an earlier opening of a file is stale. Replacements that only insert nothing are skipped and don't advance the revision.
- History keeps undo and redo stacks per document, so undo in one document never reverts another's typing. An action that changed several documents sits on each of their stacks and undoes or redoes only while it is the latest action in all of them; otherwise the session throws `undoBlocked`. A new action discards its documents' redo stacks. Closing a document drops every action that touched it, and the limits drop the oldest ones. Since a step's offsets fit only the text the step next to it leaves, an action that is lost takes along the older undo steps and the later redo steps of every document it changed, and so on through the actions those share with others (since v0.21.1). Independent actions stay.
- Typing merges into one action until any other command, a change set, or `endUndoGroup`; deletions merge the same way. Grouping uses no clock, so replaying the same commands gives the same history. Composition puts the composed text into the source at once, tracks it as marked ranges, and undoes as one action; cancelling reverts it and leaves no history; any other command, in any view, commits it.
- `HistoryLimit` bounds the number of actions and the bytes of inserted and removed text they keep, dropping the oldest action in any document first and always keeping the newest. History keeps replacement text, not snapshots, so it never pins old chunks.
- Selections are anchor and head offsets with an affinity that decides whether a caret stays before or moves after text inserted exactly at it. Mapping runs through a change's replacements in text order, so insertions sharing an offset keep their order. A non-empty selection never grows from insertions at its edges, and one inside replaced text collapses to the replacement's start. Overlapping selections merge, as do carets touching a selection. Since v0.22.0 every end stands on a character boundary after an edit: a caret inside a character that the edit joined goes to the side its affinity names, and a selection takes whole characters in.
- Caret movement covers characters, line starts and ends, and the document start and end. Grapheme boundaries come from `TextSnapshot.characterBoundary(after:)` and `(before:)` in `IntertextText`, which segment a small window starting at a known boundary (after a line terminator or between two ASCII characters, else the line start), so a step costs about 1 µs even on a 1 MiB line. Word movement and anything that depends on layout stay with the frontend, which selects the offsets it computes.
- A caret mapped through another view's edit can end up inside a cluster, for example after a combining mark is inserted next to it. Deletion and movement accept that; `select` requires character boundaries.

### Milestone 4: Synchronization and mapped presentation

- Introduce an analysis adapter receiving immutable source snapshots and returning revision-associated syntax, semantic content, diagnostics, and origin mappings. Adapt the current org/Markdown parsers; add verbatim and whole-file code projections.
- Build explicit mappings from visible content to source ranges, including removed delimiters, transformed line endings, and generated content. Retain this mapping alongside normalization rather than expecting semantic `Inline.text(String)` to recover source positions.
- First deliver source-mode editing. Enable rendered editing only for regions with a defined mapping and source replacement operation; initially keep complex transformed regions read-only. Boundary affinity determines insertion around hidden markup. Never regenerate the whole source from the semantic AST for a local edit.
- Resolve styles and decorations into immutable presentation snapshots. Emit revisioned change notifications, invalidate affected projections and analysis, and reject late results for older revisions. Make source editing available while analysis is pending.
- Begin with background full parsing as a correctness baseline. Add incremental parsing/normalization and presentation invalidation where profiling shows full work exceeds the interaction budget. Require incremental results to match full analysis, with full recomputation on ambiguous invalidation.

Acceptance: source/presentation round trips work for headings, emphasis, links, lists, and code; cursor placement in `**hello**` maps to the intended source boundary; normalized newlines do not shift source positions; stale analysis cannot replace current presentation.

Status: done in v0.12.0, in the new `IntertextPresentation` target, for org and Markdown; other formats are shown verbatim as one raw block until Phase H adds text and code projections. Analysis invalidation was settled on 2026-12-03: every revision invalidates the whole document's analysis, analysis runs again in full over the revision's snapshot, and a result replaces the shown one only when it is newer. Since v0.15.0, segmented incremental analysis builds on this (see [Milestone 8](#milestone-8-performance-and-delivery-gates)); full analysis stays the baseline it must match and the fallback. What was built:

- Origin maps live beside normalization, as decided: `NormalizationResult.origins` holds a `BlockOrigin` per block, mirroring the document the way `StyledDocument` does. Text runs, inline code, raw text, and code bodies carry `TextOrigin` segments that tile their normalized text. A segment whose text and source have the same length maps every offset; a CRLF normalized to LF gets a one-byte segment whose ends map to the ends of the CRLF. Stripped code indentation, and the spaces and tabs that prose drops from the start of its lines, show as gaps between segments. `Document` is unchanged.
- `DocumentAnalyzer` parses, normalizes, and resolves styles for one `SourceDocument` value. It is a pure function, so a host runs it in the background while editing continues on the session.
- `PresentationSnapshot` holds the document URI, the revision, the semantic content, diagnostics, and flat `PresentationBlock`s in reading order. Each block has a kind (heading with TODO keyword and tags, paragraph, code block, transclusion line, table, thematic break, verbatim text since v0.13.0, raw), the containers around it (list items with index and whether the block shows the marker, quotes, transclusion frames), resolved text and block styles, its source range, and `PresentationRun`s of styled text with decorations (link, image, inline code, raw) and origins. Decorations and kinds hold no source positions.
- `sourceOffset(at:affinity:)` and `position(forSource:affinity:)` map between block-text offsets and source offsets. A `MappingAffinity` picks the side of hidden markup: in `**hello**`, the end of `hello` maps to offset 7 with `.preceding` and to 9 with `.following`; an offset inside the `**` snaps to the nearest run. Rendered editing is possible exactly where `sourceOffset` answers.
- A transclusion shows its own line, with the link label as runs, followed by the transcluded blocks in a `.transclusion` container. The caller supplies those blocks, for example from `Workspace.expand`; they are marked generated, have no source range or origins, and are styled with the same theme. Nested transclusions inside them show as their own lines without further expansion.
- `PresentationTracker` keeps one document's newest presentation. It rejects results for other documents and results not newer than the shown one, where a higher `generation` of the analyzer is newer for the same revision, as after a change of the theme or of what a transclusion shows, reports whether the shown revision is current, and returns a `PresentationUpdate` with the changed block ranges, found by comparing blocks with their source offsets rebased to zero, so blocks an edit only moved don't count as changed.
- Measured on an Apple M3 Max in release builds, full analysis takes about 28 ms for 100 KiB of structured Markdown and 300 ms for 1 MiB. Milestone 8's 16 ms target for a 1 MiB edit therefore needs incremental analysis or a faster full pass; that work waits for profiling.

### Milestone 5: Prove terminal and graphical frontends (removed)

Removed on 2026-12-03, because Intertext contains no frontends (see [Overview](#overview)). Intertext verifies editing behavior without them: Milestone 3's command replay and property tests cover edits and history, and Milestone 4's tests cover presentation mappings. Coordinate handling, input composition, and terminal behavior are each frontend's own work.

### Milestone 6: Add optional code analysis

- Implement the documented `IntertextLSP` lifecycle, capability negotiation, full/incremental synchronization, cancellation, and restart handling after the source/session contracts are stable.
- Start with symbols, semantic tokens, and diagnostics. Normalize them into source annotations, preserve flat versus hierarchical outlines, and bind responses to document revisions. Account for unversioned diagnostic notifications explicitly.
- Validate transport and lifecycle with deterministic fake servers and exercise caller-configured real servers on macOS. Unavailable servers or unsupported features must leave editing and source preservation operational.

Acceptance: Unicode coordinates, delayed replies, server crashes, and unsupported capabilities cannot corrupt source or apply stale annotations. Standalone source files still work with no server configured.

### Milestone 7: Indexing, references, and host integration

- Connect the index and transclusion services from Phases 5 and 6 to live editing sessions and current analysis; keep code-symbol relationships separate from org/Markdown document links. Update derived indexes after edits and document identity changes.
- Return ID-insertion edits and rename/move plans to the caller as transactions and atomic change sets. The caller applies ID insertions as routine maintenance and chooses which move-plan edits to apply; Intertext never asks a user anything (see [Cross-Document Links](#cross-document-links)).
- Support source-based text/code excerpts with exact layout. Persistent symbol references require explicit fragment identity and reconciliation; changed or missing targets remain unresolved rather than silently moving to another symbol.
- Define host contracts for load/save, savepoint/dirty state, and external source replacement. The backend host owns workspace file access, encoding policy, atomic file writes, and filesystem watchers; frontends own file dialogs and clipboard. File dialogs address the backend workspace when processes run on different machines. External replacement invalidates revisions and analysis through the shared session.

Acceptance: excerpts preserve whitespace, deleted targets are reported, stale ranges are never treated as current targets, and save/load preserves source through the host contract. Concurrent external changes are reported rather than silently overwriting unsaved edits.

Status: done in v0.14.0, in the new `IntertextHost` target. What was built:

- `LiveWorkspace` owns one `Workspace` and one `EditingSession`. `WorkspaceRoot`s name directories; a URL maps to the `FileKey` of the most specific root containing it, and back. Opening a file parses it in the workspace's format for its name, opens it in the session with that format and language, and indexes it.
- Edits through `perform` and `apply` are journaled and marked in `pendingIndexUpdates`. `updateIndex()` reparses each pending document and indexes it through the workspace's per-document `update`, so a host can index on every edit or when typing pauses. Until then the index describes the older revision.
- `changeSet(for:)` turns workspace edits, such as `idInsertions` or a move plan's, into a `ChangeSet`: one `Transaction` per open document at the revision the workspace indexed, and one `ClosedFileEdit` per closed file with the `DiskVersion` it indexed. The session rejects a transaction whose document changed since, so stale ranges never reach current text; the host applies a closed-file edit only while the file is still at its version. The two halves can't be one atomic step, since only the host writes files.
- The host reports what its watcher sees. `fileChanged(at:text:version:)` indexes a closed file; reloads an open document without unsaved edits as one minimal change, which views and analysis follow like any edit; marks an open document saved when the disk already has its text; and for a document with unsaved edits keeps them and records a `DiskConflict`. `resolveConflict(in:keepingEdits:)` either keeps the edits over the new disk text or takes the disk text as one undoable change. A conflict stays when the document is undone to its saved text; nothing is left to keep then, so the host takes the disk text. Closing a document with a conflict indexes the conflict's text, the newest one known (since v0.21.2). `fileRemoved(at:)` drops a closed file from the index and leaves an open one open and unsaved.
- `saveRequest(for:)` hands the host the text snapshot, its revision, and the disk version it should still find; `didSave(_:version:)` moves the savepoint to that revision, so edits made during the write stay unsaved. Since v0.22.0 it returns `false` and changes nothing when the request is out of date: the file was reported to have changed, another save finished first, or the document was closed. Only `saveRequest(for:)` makes requests. `isDirty` compares the bytes of the current text with those of the saved text, so undoing back to it is clean again, and another spelling of the same characters, which Swift's `==` takes for equal, is an edit.
- Recovery (decided 2026-12-03): `RecoveryJournal` holds the SHA-256 digest of its base text and the changes since, in order. It is `Codable`; the host persists it where and when it likes, and may append only the new entries. `open(_:text:version:recovering:)` checks that the file on disk is still the base, then replays the journal as one undoable change, leaving the document unsaved. A document with no copy on disk embeds its base text.
- Excerpts of code blocks and verbatim text keep whole lines, so their layout and whitespace survive; the line that exhausts the budget stays whole.

### Milestone 8: Performance and delivery gates

- Record storage, snapshot, parsing, projection, position lookup, and transport timings separately; visible layout belongs to frontends. Use deterministic edit traces and document test hardware. As an initial local target, a localized edit on the 1 MiB fixture, through to an updated presentation snapshot for the affected range, should take well under a 16 ms frame budget at the 95th percentile in release builds, leaving a frontend room for its own layout. Asynchronous language-server work is excluded. Remote acknowledgement timings include network delay and are reported separately.
- For larger documents, keep source edits and presentation updates responsive while analysis runs asynchronously. Do not promise every full parse or language-server response within one frame. Investigate regressions with profiles before changing the language or storage design.
- Run meaningful property, replay, Unicode, concurrency, and adapter tests. Create a test target with each new shared source target and preserve the 100% line/region coverage goal.
- Maintain source-compatible existing parser APIs where possible; document any public API changes and apply the project's versioning rules per implemented code change. Update this design, `AGENTS.md`, and `UPDATES.md` as milestones land. Commit only when requested.
- Ship for macOS. Linux and Windows delivery are postponed (see [Platform scope](#platform-scope-decided-2026-12-03)). When they resume: native Linux builds first, and further distributions and architectures only after their actual dependencies and runtime behavior pass validation.

Status: done in v0.15.0 (Phase K), decided with the maintainer on 2026-12-03 after measuring the stages separately. Full analysis of 1 MiB of structured Markdown took 325 ms (parse 171, normalize 103, style 10, flatten 46), so no faster full pass could meet the frame budget, and incremental analysis was required. What was built:

- Parsers record, for each top-level group of nodes, the end of the furthest line they read to produce it (`NodeGroup.dependencyEnd`, measured by `LineReader`). Parsing can start again at any group boundary after the document's first content and produces the same groups, given the same text up to each group's dependency end. A search that reads to the end of the text, such as front matter or a drawer that never closes, gives its group no dependency end, so any later edit includes it.
- The normalizer joins groups into segments that share no state: a Markdown ID line and an org `#+NAME:` or `#+ATTR_INTERTEXT:` line stay with the block they annotate, and blank lines join the segment before them. Each segment is normalized, styled, and flattened on its own. Full analysis uses the same segments, so its result is what an incremental update must equal.
- A `PresentationSnapshot` stores its blocks, content, and diagnostics per segment, with positions relative to where the segment was analyzed. An edit before a segment changes only the prefix sums of segment lengths and lines, so moving the rest of the document costs no copies; positions shift when a block is read through `block(at:)`. `blocks`, `content`, and `diagnostics` build their whole value on each read.
- `DocumentAnalyzer.update(_:to:through:)` takes the changes since the snapshot, finds the unchanged prefix and suffix, and reparses from the first segment whose dependency end reaches the change. It stops as soon as a new segment ends where an old one started past the change, doubling its window until it does; the window reaches the end of the text at worst. Every other segment is reused. It falls back to full analysis for plain text, code, and unknown formats, for a change in the first segment or to the document header (front matter, the org file-level drawer, keywords that set metadata), for a snapshot of another theme, format, or `generation`, and when the changes don't lead from the snapshot's text to the document's. The snapshot keeps its text, whose chunks the next revision shares, so the unchanged parts are compared instead of trusted; that costs about 0.02 ms for 1 MiB.
- The updated snapshot records which blocks it replaced, so `PresentationTracker` reports a `PresentationUpdate` without comparing every block.
- A seeded property test applies random edits to random org and Markdown documents, alone and several at a time, and checks every update against full analysis of the new text; a concurrency test runs analyses in parallel and offers them in completion order.

Measured on an Apple M3 Max (36 GB, macOS 15.8, Swift 6.4.2, release build) with `swift run -c release IntertextTextBenchmark`: one character typed into a paragraph in the middle of the 1 MiB fixture, through to an updated presentation and the tracker's report, takes 1.12 ms median and 1.27 ms at the 95th percentile, against the 16 ms target. Mapping a source offset to a presentation position takes about 2 µs, the reverse about 1 µs. Segmented full analysis costs about 8% more than one whole-document pass (352 ms for 1 MiB) and stays the background baseline.

Measured again for v0.23.1 on the same machine, with org beside Markdown: the same content takes 314 ms for 1 MiB in org and 353 ms in Markdown, and a document of typical notes, with drawers, tags, checkboxes, and tables, 262 ms. Of 10 KiB such notes take 2.4 ms. A typed character reaches the presentation in 0.09 ms at 10 KiB, and at 1 MiB in 1.35 ms (org), 1.55 ms (Markdown), and 0.81 ms (notes), all medians. The benchmark fails when an update in org falls back to a full analysis.

The editing engine is ready when its source/session APIs preserve edits and history, map positions between source and presentation correctly, pass replay and property tests, and pass macOS validation. The reference and LSP milestones enrich that foundation without becoming prerequisites for basic editing.

## Known Open Issues

Recorded 2026-12-03. These are known gaps; the settled decisions in this document stand.

Design details still to specify:

- **GitHub anchors and ID comments.** The doc assumes GitHub ignores a heading's `<!-- id: … -->` comment when it builds the anchor. Nobody has verified this yet.
- **Markdown `id:` links outside Intertext.** GitHub and other renderers show `[x](id:…)` as a link that goes nowhere. This is an accepted trade-off, but the doc doesn't recommend path links for files that are mostly read elsewhere.

Known limitations, accepted for now:

- **org list items** can't be referenced on their own, because org doesn't allow affiliated keywords on items.
- **Sub-block ranges and code symbols** have no durable identity. They need the reconciliation policy described in [Code and verbatim text](#code-and-verbatim-text).
- **Tables and block quotes** can't be fragments until their parsers exist.
- **Nested transclusions in presentations** show as their link line: a presentation expands only the transclusions written in the shown document, because those inside transcluded content belong to the target's file, and expanding them again could recurse without end. `TransclusionExpansion` still nests for callers that need the whole tree.
- **Spans in transcluded content** are relative to the selected text, not the target file. Presentation snapshots show transcluded content unmapped and read-only; mapping it back to the target file, so it can be edited in place, isn't planned yet.
- **Plain text, and code in languages without a known comment syntax,** have no stable ID; only path links reach them.
- **Whole-file projections** are one block with one run, so a large text or code file is projected, styled, and presented as a whole on every revision; incremental analysis covers only org and Markdown. Splitting them into line segments would let them use it too.
- **Header edits analyze in full.** A change to front matter, the org file-level drawer, a metadata keyword, or a document's first segment runs a full analysis, which takes about 350 ms for 1 MiB.
- **Typography can't be verified inside Intertext.** Intertext has no frontend, so its precise-typography goal covers only the resolved style values. Whether they produce the intended layout shows only in the first editor built on Intertext, outside this repository.

Decisions still open (from `Docs/editor_foundation_handoff.md`), not postponed:

- minimum deployment versions for dependencies

Durable recovery storage was settled on 2026-12-03 (see [Milestone 7](#milestone-7-indexing-references-and-host-integration)): Intertext exposes a recovery journal per open document and the host persists it.

Postponed with Linux and Windows (see [Platform scope](#platform-scope-decided-2026-12-03)): the production transport and runtime, and any language migration. GUI toolkits are out of scope, since Intertext has no frontends.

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
- Keep Intertext flexible enough to support multiple editor experiences.

The shortest version:

> Intertext should make structured plain-text documents editable, linkable, referenceable, and beautifully typeset — without forcing an opinionated workflow or rendering model.
