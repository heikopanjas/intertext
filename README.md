# Intertext

A Swift 6 structured-document engine for org-mode and Markdown.

Intertext parses plain-text documents into a loss-preserving syntax tree and a normalized
semantic document model. It is the engine layer for a customizable, typography-aware editor,
not an editor itself. Its design keeps three concerns apart:

```text
source syntax ≠ document meaning ≠ visual appearance
```

A heading in the source says that something is a heading. User-controlled style rules, not
the parser, decide its font, size, weight, and spacing.

> **Status:** early development (v0.23.0). Parsing, normalization, style resolution, the
> document index, transclusion, source text storage, headless editing sessions, mapped
> presentation, verbatim text and code documents, and the live workspace with its host
> contract work; analysis through language servers is not implemented yet. Public APIs may
> change between minor versions until 1.0.

## Features

### Available

- **Loss-preserving parsing.** org-mode and Markdown syntax trees reproduce their source
  byte for byte, and every node carries a source span (UTF-8 offset, line, column).
- **Shared semantic model.** Both formats normalize into one `Document` of blocks and inlines,
  so equivalent org and Markdown documents produce the same structure.
- **Supported constructs** in both formats:
  - headings (org TODO keywords, tags, and statistics cookies included)
  - paragraphs
  - links
  - code blocks (org `#+BEGIN_SRC`, Markdown fenced)
  - nested ordered and unordered lists, with checkboxes (org `[ ]`, `[X]`, `[-]`; GitHub task
    lists) and org statistics cookies such as `[2/3]`
  - nested emphasis, strong, and inline code; org underline, strikethrough, and verbatim
- **Checkboxes.** List items carry their checkbox state, and org headings and list items
  their statistics cookie, outside the item and title text. `toggleCheckbox(in:at:)`
  returns one edit that ticks an item and, in org files, updates every parent checkbox and
  recounts every cookie up to the heading.
- **Tables.** org tables have rows, rules, and cells with inline content, also inside list items.
  Their text is part of `Document.plainText`, and links in them are indexed and rewritten like any other.
- **Metadata and IDs.** org `#+KEY:` keywords and the file-level property drawer, and
  Markdown front matter (a flat YAML subset, read without a YAML dependency), fill the
  document's metadata, including the merged tags of every `#+FILETAGS:` line or a
  comma-separated front matter `tags` entry. `Document.plainText` gives the reader's text, one
  block per line, for search. Stable IDs come from org `:ID:` properties, front matter `id`, and a
  trailing `<!-- id: … -->` on Markdown headings; unusable IDs produce error diagnostics.
- **Style resolution.** A `Theme` of user rules resolves a complete, platform-neutral text
  and block style for every block and inline. Rules set only the properties they name;
  text properties inherit, the innermost rule wins, and frontends map the resolved values
  onto their own text stack. Text styles carry figures (lining or old-style), ligatures, italic, underline, and
  strikethrough; block
  styles carry alignment and hyphenation. `System`, `System Serif`, and `System Mono` name the
  platform's system designs.
- **Cross-document links.** A `Workspace` parses, normalizes, and indexes files across named
  roots. Links resolve by path, `id:`, and anchor (Markdown slugs; org titles, custom IDs, and
  named blocks), with backlinks and a broken-link report. The index updates incrementally,
  writes provisional IDs into files that lack one through returned edits, and plans moves:
  path rewrites within a root, `id:` conversions across roots.
- **Fragments and transclusion.** Paragraphs, lists, list items, and code blocks can carry
  stable IDs (org `#+ATTR_INTERTEXT: :id`, Markdown `<!-- id: … -->`). org `#+TRANSCLUDE:` and a
  Markdown link followed by `<!-- transclude … -->` show a document, heading subtree, or
  block in place, always live and read-only, with org-transclusion's `:only-contents` and
  `:lines`, excerpts, nested expansion, and cycle detection. `createLink` returns the edits
  that link to any heading or block, assigning it an ID when it has none.
- **Source text storage.** `TextSnapshot` keeps exact source text in a balanced tree of
  chunks: edits return a new snapshot in microseconds, even on 10 MiB files, and earlier
  snapshots stay valid. It converts between byte offsets, lines, `SourceLocation`s, and LSP
  positions in UTF-8 or UTF-16, and rejects positions that would split a character.
  `SourceDocument` adds the URI, format, and a revision that advances with every edit.
- **Editing sessions.** `EditingSession` runs editor commands (typing, deletion, line
  breaks, selection, caret movement by grapheme cluster, input-method composition, undo,
  and redo) over several views per document, each with its own selections. Change sets
  across documents are checked against each document's revision and apply all or nothing.
  Undo history is kept per document, groups typing, and stays within a configurable
  budget. Key bindings and layout stay with the frontend.
- **Mapped presentation.** `DocumentAnalyzer` turns one revision of a document into a
  `PresentationSnapshot`: flat blocks with their list, quote, and transclusion containers,
  and runs of text with resolved styles and link or code decorations. Every run maps back
  to the source, so a frontend can place a caret in rendered text and edit the right
  bytes, with an affinity for the hidden markup around `**bold**`. Transcluded content is
  shown read-only. `PresentationTracker` keeps late background results from replacing
  newer ones and reports which blocks changed. An analyzer's `generation` tells it that
  the same text has a new look, such as another theme.
- **Incremental analysis.** `DocumentAnalyzer.update(_:to:through:)` reparses only the
  part of an org or Markdown document that an edit can affect and moves the rest without
  copying it. A character typed into a 1 MiB document reaches an updated presentation in
  about 1.3 ms at the 95th percentile on an Apple M3 Max, against a 16 ms frame. Every
  update equals a full analysis of the new text, which a property test checks on random
  edits.
- **Text and code documents.** Plain text becomes one verbatim block and a source file one
  whole-file code block, both byte for byte, so tabs, trailing spaces, mixed line endings,
  and a missing final newline survive, and org or Markdown markup in plain text stays text.
  A `LanguageTable` you can extend recognizes common languages by file name. A code file
  can opt into a stable ID with a `intertext-id:` comment on its first line, after any shebang
  or encoding line; Intertext inserts one only when you link to the file by ID. Symbols, token
  classes, and diagnostics from an analysis are tracked per source revision, so a late
  answer never replaces a newer one.
- **Live workspace.** `LiveWorkspace` keeps the index and an editing session together. The
  index follows unsaved edits when you ask it to, and ID insertions and move plans become
  revision-checked change sets, so an edit computed from an older text is rejected instead
  of landing in the wrong place. The host reads and writes files and reports what its
  watcher sees: a clean document reloads, while unsaved edits are never overwritten and
  surface as a conflict. Each open document has a `Codable` recovery journal for the host
  to persist, and reopening with it restores the unsaved edits after a crash.
- **Safe fallback.** Constructs that are not yet supported are kept as raw blocks instead of
  being misread as paragraph text.
- **Fully tested.** 100% line and region coverage across all source targets.

### Planned

- remaining org-mode and Markdown constructs (Markdown tables, block quotes, images, setext
  headings, timestamps, and more)
- optional code analysis through language servers, feeding the annotation models

The full architecture and roadmap are in
[`Docs/intertext_software_design.md`](Docs/intertext_software_design.md).

## Requirements

- Swift 6 toolchain
- macOS 14 or later

Intertext targets macOS only. Linux and Windows support is postponed until the typography
requirements are met on macOS.

## Installation

Add Intertext to your `Package.swift`. No release has been tagged yet, so depend on the
`develop` branch:

```swift
dependencies: [
    .package(url: "https://github.com/heikopanjas/intertext.git", branch: "develop")
],
targets: [
    .target(name: "MyTarget", dependencies: [.product(name: "Intertext", package: "intertext")])
]
```

## Usage

```swift
import IntertextMarkdown
import IntertextNormalize
import IntertextOrg

let source = "* Notes\nSome /emphasized/ text with a [[https://example.com][link]].\n"
let syntaxTree = try OrgParser().parse(source)
assert(syntaxTree.reconstructedSource == source)

let result = Normalizer().normalize(org: syntaxTree)
for block in result.document.blocks {
    print(block)
}

let markdown = try MarkdownParser().parse("# Notes\n\nSome **strong** text.\n")
let document = Normalizer().normalize(markdown: markdown).document
```

Resolve styles with a theme. The styled tree mirrors the document node for node:

```swift
import IntertextStyle

let theme = Theme(rules: [
    StyleRule(selector: .document, textStyle: TextStyleOverrides(fontFamily: "Iowan", fontSize: 15)),
    StyleRule(selector: .heading(level: 1), textStyle: TextStyleOverrides(fontSize: 28, fontWeight: .bold)),
    StyleRule(selector: .strong, textStyle: TextStyleOverrides(fontWeight: .heavy))
])
let styled = theme.resolve(document)
print(styled.blocks[0].textStyle)  // Iowan, 28, bold
print(styled.blocks[1].inlines[1].textStyle)  // Iowan, 15, heavy
```

Index files and plan a move. Intertext never writes files; it returns edits:

```swift
import IntertextIndex
import IntertextWorkspace

var workspace = Workspace()
try workspace.update(file: FileKey(root: "notes", path: "design.md"), source: "---\nid: design\n---\n# Typography\n")
try workspace.update(file: FileKey(root: "notes", path: "plan.org"), source: "See [[file:design.md::*Typography][the design]].\n")

let design = FileKey(root: "notes", path: "design.md")
print(workspace.index.backlinks(to: design).map(\.rawDestination))  // ["file:design.md::*Typography"]

let plan = workspace.planMove(from: design, to: FileKey(root: "notes", path: "docs/design.md"))
print(plan.updates.flatMap(\.edits).map(\.edit.replacement))  // ["file:docs/design.md::*Typography"]
print(workspace.idInsertions.map(\.file.path))  // ["plan.org"]: it has no ID yet
```

Edit through a session. It never touches files; the host loads and saves text:

```swift
import Foundation
import IntertextCore
import IntertextEditor
import IntertextText

var session = EditingSession()
let uri = URL(fileURLWithPath: "/notes/a.md")
try session.open(SourceDocument(identity: SourceIdentity(uri: uri, format: .markdown, language: nil), text: TextSnapshot("# Notes\n")))
let view = try session.openView(on: uri)
_ = try session.perform(.move(.documentEnd, extending: false), in: view)
let changes = try session.perform(.type("Hello"), in: view)
print(changes[0].revision)  // SourceRevision(value: 1)
_ = try session.perform(.undo, in: view)
print(session.documents[uri]?.text.string ?? "")  // "# Notes\n"
```

Present a revision and map a rendered caret back to the source:

```swift
import IntertextPresentation

let snapshot = DocumentAnalyzer().analyze(SourceDocument(
    identity: SourceIdentity(uri: uri, format: .markdown, language: nil), text: TextSnapshot("**hello** world")))
print(snapshot.blocks[0].text)  // "hello world"
print(snapshot.sourceOffset(at: PresentationPosition(block: 0, offset: 5), affinity: .preceding) ?? -1)  // 7, inside the **
```

Give a script a stable ID. Intertext reads the marker and returns the edit that adds one:

```swift
import IntertextCode

let script = "#!/usr/bin/env python3\nprint(1)\n"
let python = LanguageTable().language(forPath: "tools/build.py")
let header = CodeHeader(source: script, comment: python?.comment ?? CommentSyntax(prefix: "#"))
print(header.marker == nil)  // true: no ID yet
print(header.markerInsertion(id: "build-tool").replacement)  // "# intertext-id: build-tool\n", after the shebang
print(Normalizer().normalize(code: script, language: python).document.blocks.count)  // 1, the whole file
```

Keep a workspace live while editing. The host does all file access:

```swift
import IntertextHost

var live = LiveWorkspace(roots: [WorkspaceRoot(name: "notes", directory: URL(fileURLWithPath: "/notes"))])
let note = URL(fileURLWithPath: "/notes/todo.md")
try live.open(note, text: "# Todo\n", version: DiskVersion("mtime-1"))
let editor = try live.openView(on: note)
_ = try live.perform(.type("Draft "), in: editor)
print(live.isDirty(note))  // true
let journal = try JSONEncoder().encode(live.recoveryJournal(for: note))  // persist it for crash recovery
live.updateIndex()  // when typing pauses
if let request = live.saveRequest(for: note) {
    // Write request.text.string to disk, then:
    live.didSave(request, version: DiskVersion("mtime-2"))  // false when the file changed meanwhile
}
print(live.isDirty(note))  // false
```

## Modules

| Module | Purpose |
|---|---|
| `IntertextCore` | Semantic document model, source locations, diagnostics, analysis annotations, shared scanning |
| `IntertextOrg` | org-mode parser and syntax tree |
| `IntertextMarkdown` | Markdown parser and syntax tree |
| `IntertextNormalize` | Converts both syntax trees into the semantic model |
| `IntertextStyle` | Style rules, themes, and cascade resolution into complete text and block styles |
| `IntertextIndex` | Incremental, format-free index: link resolution, backlinks, broken links, ID claims |
| `IntertextReferences` | Resolved transclusion references (data model) |
| `IntertextEditor` | Editing sessions: commands, change sets, undo history, and per-view selections; plus the `EditorModel` data model |
| `IntertextWorkspace` | Parses, normalizes, and indexes workspace files; ID insertion, link creation, move plans, transclusion expansion, and checkbox toggling |
| `IntertextPresentation` | Analysis adapter and presentation snapshots: styled runs, containers, decorations, source mappings, and incremental updates |
| `IntertextText` | Source text storage: immutable snapshots, line lookup, and offset, location, and LSP position conversions |
| `IntertextCode` | Languages by file name, comment syntax, and the `intertext-id:` marker of source code files |
| `IntertextHost` | Live workspace: index and session together, change sets, load, save, external changes, and recovery journals |

The `Intertext` library product includes all modules.

## Development

```bash
swift build             # build
swift test              # run all tests
Scripts/coverage.sh     # run tests and enforce 100% line and region coverage
swift format lint --strict --recursive Sources Tests Benchmarks Package.swift
swift run -c release IntertextTextBenchmark   # time storage, analysis stages, and incremental edits
```

Work happens on the `develop` branch; `main` is reserved for releases. GitHub Actions lints
and tests every push and pull request, publishes a prerelease for each push to `develop`,
and publishes a release when `develop` is merged into `main`. Contributor and coding-agent
conventions, including the release process, are in [`AGENTS.md`](AGENTS.md), and the change
history is in [`UPDATES.md`](UPDATES.md).

## License

Intertext is available under the MIT license. See [`LICENSE`](LICENSE).
