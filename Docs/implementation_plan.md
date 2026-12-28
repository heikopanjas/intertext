# Intertext Implementation Plan

Created 2026-12-03 at v0.5.0. This plan turns [intertext_software_design.md](intertext_software_design.md) into ordered, actionable phases. The design stays the source of truth for *what* to build. This plan says *in which order* and *when a phase is done*. When the two disagree, fix the design first, then this plan.

Phases are lettered so they don't clash with the design's numbered Phases (engine track) and Milestones (editor track). Each phase names the design section it implements.

| Phase | Implements | Track | Depends on |
|---|---|---|---|
| A | Style resolution (design Phase 4) | engine | none |
| B | Metadata and identity parsing (Phase 5 prerequisites) | engine | none |
| C | Index and link resolution (Phase 5) | engine | B |
| D | Fragments and transclusion (Phase 6) | engine | A, C |
| E | Source storage (Milestone 2) | editor | none |
| F | Transactions, history, sessions (Milestone 3) | editor | E |
| G | Analysis adapter and presentation (Milestone 4) | editor | A, F |
| H | Text and code documents (planned extension) | editor | E, C |
| I | Optional LSP analysis (Milestone 6) | editor | G, H |
| J | Live index and host integration (Milestone 7) | join | C, D, F, G |
| K | Performance and delivery gates (Milestone 8) | all | continuous, final gate after J |
| L | Checkboxes, progress cookies, and toggling | engine | G, J |
| M | File tags and public plain text | engine | B |
| N | Typography properties in styles | engine | A, G |

Postponed and not planned here: Milestone 1 (Linux), Windows, and the transport evaluation. Removed: Milestone 5 (frontends).

A and B are independent and can run in parallel. E is independent of the engine track, but the roadmap puts the engine track first, so start E after D unless capacity allows overlap.

## Definition of done (every phase)

A phase is done only when all of these hold:

- [ ] `Scripts/coverage.sh` passes: all tests green, 100% line and region coverage
- [ ] `swift format lint --strict --recursive Sources Tests Benchmarks Package.swift` reports nothing
- [ ] every new source target has a matching test target in the same change
- [ ] public API has DocC `///` comments; non-obvious invariants are documented at the type that enforces them
- [ ] the design doc's status line for the implemented Phase or Milestone is updated
- [ ] `AGENTS.md`, `UPDATES.md`, and `README.md` (features, modules) reflect the change
- [ ] `VERSION` is bumped per the `semantic-versioning` skill. Before 1.0, new or breaking API is a MINOR bump
- [ ] the maintainer reviewed and approved the commits

Load `swift-coding-conventions` and `swift-testing-pro` before writing Swift, and `swift-concurrency-pro` for any concurrent code.

## Interim edit contract (applies to C and D)

The engine track emits edits (ID insertions, link creation, move plans) before Phase F delivers revisions and transactions. Until then:

- [x] add `SourceEdit` to `IntertextCore`: a UTF-8 byte range plus replacement text, made against one exact source text (v0.8.0)
- [x] edits for several files that belong together: `FileEdit`, `LinkUpdate`, and `MovePlan` in `IntertextWorkspace` carry them with their reasons instead of a separate `SourceEditGroup`; informational until F makes them atomic
- [x] document that a caller must apply an edit to the exact text it was computed from, or recompute it

Phase F replaces this contract with revision-checked transactions and atomic change sets, keeping `SourceEdit` as the payload.

---

## Phase A: Style resolution

Implements design Phase 4 and [Resolving overlapping rules](intertext_software_design.md#resolving-overlapping-rules-decided-2026-12-03).

**Goal:** given a `Document` and a theme, produce a complete, platform-neutral resolved style for every block and inline run.

Tasks:

- [x] split rule-side and resolved types in `IntertextStyle`: `TextStyleOverrides` and `BlockStyleOverrides` with every property optional; `TextStyle` and `BlockStyle` become the complete resolved values
- [x] move paragraph spacing out of `TextStyle`; it duplicates `BlockStyle.marginBefore`/`marginAfter`, and block properties don't inherit
- [x] add built-in defaults so every property always has a value
- [x] add `Theme`, an ordered list of `StyleRule`s. At construction, merge rules with the same selector in declaration order, so the later rule wins and lookup is O(1) per selector
- [x] add the resolver: one pass over the document, keeping a stack of enclosing blocks and inlines. Order: defaults, `.document`, blocks outermost first, inlines outermost first. Text properties inherit; block properties come only from the matching block's rule or the defaults
- [x] map every `Block` and `Inline` case to its selector: `heading(level:)`, `list(depth:)` with depth counted from 1, `paragraph`, `codeBlock`, `quote`, `emphasis`, `strong`, `underline`, `strikethrough`, `inlineCode`
- [x] define the output, a styled tree that mirrors `Document` with resolved styles per block and run. Keep it value-typed and `Sendable`; Phase G builds presentation snapshots from it

Tests:

- [x] the worked example from the design (strong inside heading 1) gives exactly family Iowan, size 28, weight heavy
- [x] cascade order, last-declared-wins for equal selectors, and block properties not inheriting
- [x] every selector with a document node is reachable from a parsed org and Markdown document (`.orgTodoKeyword` and `.orgPropertyDrawer` have no node yet)
- [x] the same document with two themes gives different styles and an unchanged `Document`

Status: **done in v0.6.0** (2026-12-03). The styled tree holds styles only and mirrors `Document` node for node; list items appear as children of their list. 94 source files, 957 regions, 2682 lines, all at 100% coverage.

## Phase B: Metadata and identity parsing

Implements the parser prerequisites in design Phase 5: [Document identity](intertext_software_design.md#document-identity), [Heading identity](intertext_software_design.md#heading-identity), [Markdown Scope](intertext_software_design.md#markdown-scope).

**Goal:** both parsers read every identity and metadata carrier byte-exactly, and `Normalizer` fills `Document.metadata`, a document ID, and `Heading.id`.

Tasks, shared:

- [x] add ID validation in `IntertextCore` at `package` access: non-empty, printable, no whitespace, `[`, `]`, `<`, `>`, or `-->`
- [x] add `Document.id: String?` and `Heading.id: String?`
- [x] diagnostics: error for a present but unusable ID (invalid characters, non-scalar value, repeated key or property); a note for front matter left out of `metadata`

Tasks, org:

- [x] file-level property drawer before the first heading, and `#+KEY: value` keywords, filling `metadata`. `:ID:` becomes `Document.id`
- [x] heading planning lines (`SCHEDULED:`, `DEADLINE:`, `CLOSED:`), kept raw in the syntax tree, so the drawer after them is found
- [x] heading property drawers. `:ID:` becomes `Heading.id`; `CUSTOM_ID` is kept for anchors in C
- [x] affiliated keywords `#+NAME:` and `#+ATTR_INTERTEXT:`, attached to the following element in the syntax tree. Normalization of fragment IDs waits for D

Tasks, Markdown:

- [x] front matter: a `---` block at the very start, parsed as flat YAML (top-level `key: value`, plain or quoted scalars). `id` becomes `Document.id`; everything else goes to `metadata`, and anything unparsed stays raw
- [x] a trailing `<!-- id: … -->` on ATX heading lines: removed from the title, stored in `Heading.id`, byte-exact in the syntax tree. Setext headings aren't parsed yet; their comment waits for setext parsing

Tests:

- [x] the existing round-trip property suites still pass with the new constructs, and the syntax tree reproduces the source byte for byte
- [x] a table of valid and invalid IDs per carrier, including repeated keys and non-scalar YAML
- [x] org drawers with and without planning lines, and drawers that aren't property drawers staying raw

Manual check, recorded in the design's Known Open Issues: push a sample Markdown file with a heading ID comment to GitHub and confirm the heading anchor ignores the comment.

Status: **done in v0.7.0** (2026-12-03), except the manual GitHub check, which needs a pushed sample and stays in Known Open Issues. Keyword lines, drawers, front matter, and planning lines never become blocks; affiliated keywords wait in the syntax tree for C and D. 104 source files, 1233 regions, 3264 lines, all at 100% coverage.

## Phase C: Index and link resolution

Implements design Phase 5: [Workspace roots](intertext_software_design.md#workspace-roots), [Link syntax and resolution](intertext_software_design.md#link-syntax-and-resolution), [Link model](intertext_software_design.md#link-model), [Document index](intertext_software_design.md#document-index), [Rename and move](intertext_software_design.md#rename-and-move).

**Goal:** an incrementally updated index over workspace roots that resolves every link form and plans moves. This is a breaking API change to `IntertextIndex` and `IntertextReferences`.

Tasks, model:

- [x] add `FileKey`, `DocumentRef`, `AddressKey`, `LinkKind`, and `UnresolvedReason` to `IntertextIndex`; `LinkAddress` and `Anchor` went to `IntertextCore` instead, because the `Normalizer` produces them (decided 2026-12-03)
- [x] reshape `LinkTarget` (drop `path`; add `section`, `anchor`, `fragment`; use `DocumentRef`) and `DocumentLink` (`FileKey` source, address, required spans)
- [x] move `HeadingID` and `FragmentID` from `IntertextReferences` to `IntertextIndex`; delete `ReferenceTarget`
- [x] add `Link.destinationSpan` in `IntertextCore`, filled by `Normalizer` from the syntax trees

Tasks, resolution:

- [x] write the slug algorithm into the design (Unicode, punctuation, emoji, duplicate suffixes `-1`, `-2`), then implement it. This closes a Known Open Issue
- [x] address parsing per format, in the `Normalizer`: org typed links (`file:`, `id:`), untyped links (a path only with `/`, `./`, or `../`), and search options (`::*Title`, `::#id`, `::name`); Markdown percent-decoding, `#anchor`, and `id:`. Check for `id:` and `file:` before URL detection. `Heading.customID` and the `name` of paragraphs, lists, and code blocks feed anchors
- [x] path resolution within the linking document's root: relative paths, leading `/`, `outsideRoot`, no extension guessing
- [x] anchor resolution: first match in document order; records the anchor kind and the matched node's span

Tasks, index:

- [x] `DocumentIndex` with `files`, `filesByID`, `linksBySource`, `linksByTarget`, and `linksByAddress`
- [x] `update(file:document:)` and `remove(file:)`: replace the file's links, then re-resolve exactly the links whose address keys changed. Duplicate IDs resolve as `ambiguousID`, and removing a duplicate restores the links
- [x] emit an ID-insertion `SourceEdit` for a document without an ID, and none for an unusable one; done by the new `IntertextWorkspace` target, which owns all format-specific edits (decided 2026-12-03)
- [x] `Workspace.planMove(from:to:)`: path rewrites, the moved file's own relative links, `id:` conversions where a path can't follow with their ID insertions collected per file, a reason per update, and each link's result if its edit is skipped. Anchored links across roots get `anchorCannotFollow` until D can insert heading IDs

Tests:

- [x] resolution table tests for every link form in both formats
- [x] property test: any sequence of `update`/`remove` calls gives the same index as a full rebuild from the final files. This is the main guard for incremental correctness
- [x] duplicate-ID add and remove, cross-root moves, a declined rewrite resolving to a different file, and `outsideRoot`

Status: **done in v0.8.0** (2026-12-03). The interim `SourceEdit` contract landed in `IntertextCore`; multi-file grouping lives in `MovePlan` and `FileEdit` in `IntertextWorkspace` instead of a `SourceEditGroup`. 129 source files, 1665 regions, 4133 lines, all at 100% coverage.

## Phase D: Fragments and transclusion

Implements design Phase 6: [Referenceable Fragments and Transclusion](intertext_software_design.md#referenceable-fragments-and-transclusion).

**Goal:** paragraphs, lists, list items, and code blocks can carry IDs, and transclusions resolve and expand live.

Tasks, fragments:

- [x] add `id: String?` to `Paragraph`, `ListBlock`, `ListItem`, and `CodeBlock`
- [x] org: `#+ATTR_INTERTEXT: :id` on paragraphs, lists, and source blocks (parsed in B) becomes the block's `id`
- [x] Markdown: a comment inside paragraph text identifies the paragraph; inside a list item's own text, the whole item; on its own line directly above a block, that block. `Normalizer` removes it from content
- [x] index fragment IDs in the shared namespace; resolve `id:` links to fragments and `#+NAME:` anchors to blocks

Tasks, transclusion:

- [x] rename `QuotedReference` to `Transclusion`, `QuoteDisplayMode` to `TransclusionDisplayMode`, and `EditorModel.quotedReferences` to `transclusions`; add `TransclusionSelection`
- [x] add a core-level `Block.transclusion(TransclusionBlock)` case holding the link and options, so `IntertextCore` doesn't depend on `IntertextReferences`; `TransclusionDisplayMode` and `TransclusionSelection` moved to `IntertextCore`
- [x] parse org `#+TRANSCLUDE:` (with `:only-contents`, `:lines`, `:intertext-display`; other options kept raw) and the Markdown link plus `<!-- transclude … -->` paragraph
- [x] add `.transclusion(kind)` to `StyleSelector` and `transclusionDisplay` to `BlockStyle`, integrated with A's resolver (default `.full`)
- [x] `Workspace.expand` (the workspace is the document provider) applies the fixed order: content, only-contents, lines, re-parse, nested expansion, display mode. Excerpts count grapheme clusters; without a length they keep the first block. It enforces a configurable depth limit and detects cycles by target identity on the expansion path. The caller supplies display modes
- [x] index transclusions as `LinkKind.transclusion`, so they appear in backlinks
- [x] `Workspace.createLink` to a `LinkDestination` returns a `LinkCreation` (ID insertion plus link); move plans now convert anchored links across roots the same way

Tests:

- [x] the option-order example from the review: lines 3 to 5 with and without `only-contents`
- [x] cycles (A to B to A), two fragments of the same document (not a cycle), depth limit, and an unresolved target
- [x] a list item with a sublist: the marker identifies the whole item

Status: **done in v0.9.0** (2026-12-03). Parsers gained non-throwing `syntaxTree(_:)` entry points so expansion can re-parse without an unreachable error path. 146 source files, 2062 regions, 4994 lines, all at 100% coverage.

## Phase E: Source storage

Implements [Milestone 2](intertext_software_design.md#milestone-2-source-storage-and-coordinate-maps).

**Goal:** a new `IntertextText` target with indexed, snapshot-able text storage and checked coordinate conversions.

Tasks:

- [x] add the `IntertextText` and `IntertextTextTests` targets; `IntertextText` depends only on `IntertextCore`
- [x] shared source document: exact text, URI, format or language identity, and a revision
- [x] balanced piece tree with retained chunks and cached UTF-8, UTF-16, and line metrics; immutable snapshots
- [x] range reads, line lookup, and atomic range replacement; checked conversions between source locations and LSP UTF-8/UTF-16 positions
- [x] line terminators: preserve existing ones; new breaks use the document's first terminator, or LF

Tests and gates:

- [x] randomized edits against a `String` oracle; snapshots unchanged after later edits
- [x] round trips for empty files, CRLF splits, non-ASCII text, and a missing final newline
- [x] a benchmark for localized edits on the 1 MiB fixture, recorded for K

Status: **done in v0.10.0** (2026-12-03). `IntertextText` keeps chunks of about 2 KiB in a persistent AVL tree; an edit rewrites the chunks next to its range together with the new text, so typing never fragments the tree. `SourceIdentity` and `SourceRevision` live in `IntertextCore`. Verbatim text and code projections remain Phase H. 160 source files, 2266 regions, 5449 lines, all at 100% coverage.

Benchmark baseline for K, from `swift run -c release IntertextTextBenchmark` on an Apple M3 Max (2026-12-03). Each cell is the median / 95th percentile in microseconds over 2,000 operations; edits type or delete one byte at a cursor in the middle and keep every earlier snapshot alive.

| Fixture | Load (ms) | Insert | Delete | Line lookup | Offset to UTF-16 | UTF-16 to offset |
|---|---|---|---|---|---|---|
| 100 KiB | 0.2 | 6.1 / 8.6 | 7.4 / 9.9 | 3.4 / 6.2 | 6.7 / 12.5 | 8.1 / 15.8 |
| 1 MiB | 1.5 | 7.4 / 9.1 | 8.8 / 11.2 | 3.5 / 6.3 | 7.0 / 13.1 | 8.2 / 15.8 |
| 10 MiB | 14.9 | 8.8 / 10.8 | 10.2 / 12.3 | 3.9 / 6.8 | 7.6 / 13.2 | 9.3 / 16.1 |
| 1 MiB, one line | 1.5 | 7.5 / 9.7 | 8.8 / 11.1 | 0.0 / 0.1 | 6.5 / 7.3 | 6.8 / 6.9 |

Phase F added a caret step column: one `characterBoundary(after:)` and one `characterBoundary(before:)` at a random offset. Median / 95th percentile in microseconds: 0.4 / 0.8 (100 KiB), 0.6 / 1.0 (1 MiB), 0.8 / 1.4 (10 MiB), and 0.6 / 1.2 (1 MiB, one line). The other columns matched the baseline within noise.

Most of an edit's cost is rescanning the rewritten chunks; the tree depth adds little between 100 KiB and 10 MiB.

## Phase F: Transactions, history, and sessions

Implements [Milestone 3](intertext_software_design.md#milestone-3-transactions-history-and-view-state).

**Goal:** a headless editing session in `IntertextEditor` with commands, revision-checked transactions, undo, logical selections, and atomic change sets across documents.

Tasks:

- [x] commands: insert, delete, replace, selection, movement, undo, and redo. Key bindings stay outside Intertext
- [x] transactions validated against an expected revision: non-overlapping edits apply atomically; invalid ranges and stale revisions are rejected without partial changes
- [x] atomic change sets across documents. This replaces the interim `SourceEditGroup` from C and D
- [x] undo grouping by command, typing, and composition boundaries; a bounded history budget
- [x] selections as anchor and head with affinity, transformed through edits; several independent logical views per document
- [x] keep `EditorModel` compatible as a data projection (unchanged)

Tests: command replay gives identical source and history; undo and redo restore exact text; a two-document change set applies and undoes as one, and a stale revision in either document rejects both.

Status: **done in v0.11.0** (2026-12-03). `EditingSession` in `IntertextEditor` owns the documents, views, and an `EditHistory` with undo and redo stacks per document; a change set's action sits on the stack of every document it changed and undoes only while it is the latest action in each. `[Transaction]` is the change set; `TextReplacement(SourceEdit)` turns the engine's edits into transaction payloads. Caret movement by grapheme cluster lives in `IntertextText` (`characterBoundary(after:)` and `(before:)`) and reads a 64-byte window, widening only for longer clusters. Word movement and up and down stay with the frontend for now. 182 source files, 2602 regions, 6126 lines, all at 100% coverage.

## Phase G: Analysis adapter and presentation

Implements [Milestone 4](intertext_software_design.md#milestone-4-synchronization-and-mapped-presentation).

**Goal:** revisioned presentation snapshots with resolved styles and source mappings. Intertext stops here, and frontends render.

Open decision to settle first: the analysis invalidation strategy (Known Open Issues). Settled 2026-12-03: every revision invalidates the whole document's analysis and is analyzed again in full; a result is shown only when it is newer than the one shown. Incremental analysis waits for K's measurements.

Tasks:

- [x] add the `IntertextPresentation` and `IntertextPresentationTests` targets
- [x] an analysis adapter that runs over immutable snapshots: parse, normalize, and resolve styles (A), tagged with the revision
- [x] origin maps from presentation runs to source ranges, covering removed delimiters, normalized line endings, and generated content
- [x] presentation snapshots: content runs, resolved styles, decorations, and transclusion frames, with transcluded content marked as generated and read-only
- [x] revisioned change notifications; late results for older revisions are rejected
- [x] start with full parsing in the background, and add incremental work only where measurements in K demand it

Tests: source and presentation round trips for headings, emphasis, links, lists, and code; the cursor boundary in `**hello**`; normalized newlines don't shift positions; stale analysis never replaces current presentation.

Status: **done in v0.12.0** (2026-12-03). The normalizer now returns `NormalizationResult.origins`, a `BlockOrigin` tree that mirrors the document like `StyledDocument` does, with `TextOrigin` segments for every text run, inline code, raw text, and code body. `DocumentAnalyzer` turns a `SourceDocument` into a `PresentationSnapshot` of flat `PresentationBlock`s with container paths, styled `PresentationRun`s, and `RunDecoration`s; `sourceOffset(at:affinity:)` and `position(forSource:affinity:)` map both ways. `PresentationTracker` accepts only newer results and reports the changed block ranges as a `PresentationUpdate`. Transcluded content comes from a caller-supplied closure, such as a workspace's expansion, and is generated and unmapped. `IntertextPresentation` depends on the parsers and the normalizer as well as `IntertextCore`, `IntertextText`, and `IntertextStyle`, because the analysis adapter lives in it. 199 source files, 2782 regions, 6567 lines, all at 100% coverage.

Full analysis of structured Markdown (headings, emphasis, links, lists, code), from `swift run -c release IntertextTextBenchmark` on the same Apple M3 Max: 29.0 / 29.4 ms (median / 95th percentile) for 100 KiB and 315.9 / 321.5 ms for 1 MiB, after prose lines began dropping their indentation (27.7 / 28.4 and 299.7 / 302.7 before). K's target of well under 16 ms for a 1 MiB edit needs incremental analysis or a much faster full pass.

## Phase H: Text and code documents

Implements the [planned extension](intertext_software_design.md#planned-extension-general-text-and-source-code), steps 1 and 2, and opt-in identity from [Rename and move](intertext_software_design.md#rename-and-move).

Tasks:

- [x] a verbatim text projection and a whole-file `CodeBlock` projection over E's source documents
- [x] revision-associated annotation models over source ranges
- [x] the opt-in `intertext-id:` line comment on the first line, or after a shebang or encoding line. Include a built-in table of comment syntaxes that callers can extend. Insert the marker only on request
- [x] index text and code files by `FileKey`, and by ID when the marker exists

Tests: the exact round-trip scenarios listed in the design's extension section; org and Markdown markers inside general text stay verbatim.

Status: **done in v0.13.0** (2026-12-03). `SourceFormat` gained `.text` and `.code`. `Normalizer().normalize(text:)` projects plain text into one `VerbatimBlock` (new `Block.verbatim` case, `.verbatim` style selector and presentation kind), and `normalize(code:language:)` projects code into one whole-file `CodeBlock`. Both keep the source byte for byte, CRLF included, and always produce one block. The new `IntertextCode` target holds `LanguageTable` (built-in languages by extension and file name, plain text extensions, extensible by appending), `CommentSyntax` (prefix and optional suffix, so CSS and HTML can carry a marker too), and `CodeHeader`, which reads the marker from the first three lines and builds the edit that inserts one. The annotation models went to `IntertextCore`, as the design's module boundaries ask: `SourceAnnotations`, `SymbolOutline`, `TokenClassification`, `AnalysisDiagnostic`, and `AnnotationTracker`, which keeps symbols, tokens, and diagnostics apart and accepts answers for the same or a newer revision. `Workspace` reads text and code files, indexes them by key and by marker ID, never assigns them a provisional ID, and inserts a marker only for `createLink` or a move plan. `DocumentAnalyzer` presents both. 217 source files, 2956 regions, 6999 lines, all at 100% coverage.

## Phase I: Optional LSP analysis

Implements [Milestone 6](intertext_software_design.md#milestone-6-add-optional-code-analysis). Optional; schedule it when code analysis is wanted.

Tasks: the `IntertextLSP` target with lifecycle, capability negotiation, full and incremental synchronization, cancellation, and restart; symbols, semantic tokens, and diagnostics as revision-bound annotations; tests against deterministic fake servers, plus checks against a configured real server on macOS.

## Phase J: Live index and host integration

Implements [Milestone 7](intertext_software_design.md#milestone-7-indexing-references-and-host-integration).

Open decision to settle first: durable recovery storage for unsaved edits (Known Open Issues). Settled 2026-12-03: Intertext exposes a `Codable` recovery journal per open document (the base text's digest plus the edits since) and restores from it; the host decides where and when to persist it. Intertext still never writes files.

Tasks:

- [x] sessions feed the index: an edit updates the index incrementally through C's `update`
- [x] ID-insertion edits and move plans become transactions and change sets (F), applied through open sessions
- [x] host contracts: load and save, dirty state, savepoints, and external source replacement. The caller owns file access and watchers; external changes invalidate revisions
- [x] exact-layout excerpts for text and code transclusions

Tests: deleted targets are reported; stale ranges are never used as current targets; save and load preserve source exactly; a concurrent external change is reported and never overwrites unsaved edits.

Status: **done in v0.14.0** (2026-12-03). The new `IntertextHost` target holds `LiveWorkspace`, which keeps a `Workspace` and an `EditingSession` together and maps URLs to `FileKey`s through named `WorkspaceRoot`s, the most specific first. Edits through it are journaled and wait in `pendingIndexUpdates` until `updateIndex()` reparses those documents, so the host decides when indexing runs. `changeSet(for:)` turns workspace edits into one `Transaction` per open document, at the revision the workspace indexed, and one `ClosedFileEdit` per closed file, at the disk version it indexed; a document edited since rejects its transaction as stale. The host reports disk content with `fileChanged(at:text:version:)` and `fileRemoved(at:)`, using its own `DiskVersion` tokens: a closed file is indexed, a clean open document reloads one minimal change, and a dirty one keeps its edits and gets a `DiskConflict` that `resolveConflict(in:keepingEdits:)` settles. `saveRequest(for:)` and `didSave(_:version:)` move the savepoint; `isDirty` compares with the saved text, so undoing back to it is clean. `RecoveryJournal` is `Codable`, verified by a SHA-256 digest of its base, and replayed by `open(_:text:version:recovering:)` as one undoable change. Code and plain text excerpts now keep whole lines. Also fixed: a presentation no longer expands transclusions inside transcluded content, which could recurse without end. 233 source files, 3125 regions, 7400 lines, all at 100% coverage.

## Phase K: Performance and delivery gates

Implements [Milestone 8](intertext_software_design.md#milestone-8-performance-and-delivery-gates). Runs alongside every phase from E on, with a final gate after J.

Tasks:

- [x] separate timings for storage, snapshots, parsing, projection, position lookup, and style resolution, using deterministic edit traces and documented hardware. Storage and position lookup have a baseline from Phase E; full analysis has one from Phase G
- [x] target: a localized edit on the 1 MiB fixture, through to an updated presentation snapshot, well under 16 ms at p95 in release builds
- [x] property, replay, Unicode, and concurrency tests maintained; coverage gate kept at 100%
- [x] the API compatibility review and release notes for each release

Status: **done in v0.15.0** (2026-12-03). The stage timings showed full analysis of 1 MiB at 325 ms (parse 171, normalize 103, style 10, flatten 46), so the maintainer chose segmented incremental analysis: parsers record each top-level group's lookahead, the normalizer joins groups into segments that share no state, snapshots store segments with relative positions, and `DocumentAnalyzer.update(_:to:through:)` reparses only from the first segment whose lookahead reaches the change until the parse meets the old segments again. A typed character in the middle of the 1 MiB fixture reaches an updated presentation and tracker report in 1.12 ms median and 1.27 ms p95 (Apple M3 Max, release build), and presentation position mapping takes 1 to 2 µs. A seeded property test checks incremental updates against full analysis on random org and Markdown edits; a concurrency test offers parallel analyses in completion order. The API review and the draft notes for the first release are in [api_review.md](api_review.md); CI's release notes list the commits. 246 source files, 3370 regions, 7976 lines, all at 100% coverage.

## Phase L: Checkboxes and progress cookies

Extends the list and heading constructs of the design's Phase 2 and the editing of Milestone 3. Version 0.17.0.

Today `ListItem` holds only `blocks`, `id`, and `span`, so `- [ ] Milk` reaches the document as paragraph text `[ ] Milk`.

Tasks:

- [x] `IntertextCore`: `public enum CheckboxState: Sendable, Equatable { case unchecked, checked, partial }`
- [x] `IntertextCore`: `checkbox: CheckboxState?` and `checkboxSpan: SourceSpan?` (the three bytes `[ ]`) on `ListItem`
- [x] `IntertextCore`: `public struct ProgressCookie` with `kind` (`.fraction`, `.percent`) and `span`, and a `progress: ProgressCookie?` field on `Heading` and `ListItem`. Like `todoKeyword` and `tags`, the cookie is kept out of the title inlines
- [x] `IntertextOrg`: parse `[ ]`, `[X]`, `[x]`, `[-]` right after a list marker and its spaces into `OrgListItem`; parse `[/]`, `[n/m]`, `[%]`, `[n%]` in headings and list item first lines
- [x] `IntertextMarkdown`: parse GitHub task lists, `- [ ]` and `- [x]`, into the same model (no partial state, no cookies)
- [x] `IntertextNormalize`: fill the new fields; source fidelity stays byte for byte
- [x] `IntertextPresentation`: `checkbox: CheckboxState?` on `PresentationContainer.listItem`; the bracket bytes are hidden like other markup, with the same caret affinity rules as `**bold**`
- [x] `IntertextWorkspace`: `toggleCheckbox(in file: FileKey, at offset: Int) throws(WorkspaceError) -> FileEdit`. It flips the item at `offset` (unchecked or partial becomes checked, checked becomes unchecked) and, in the same edit, updates every ancestor the org way: a parent checkbox becomes checked when all children are, partial when some are, unchecked when none are; every cookie on the path is recounted over direct children

Tests: round trip stays exact for every checkbox and cookie form, in both formats; toggling the last open child of a three-level list updates the child, both parents, and the cookie `[2/3]` to `[3/3]` in one `FileEdit`; `LiveWorkspace.changeSet(for:)` turns that edit into a revision-checked change set that applies and undoes as one step; an offset outside any checkbox item throws a dedicated `WorkspaceError` case.

Status: **done in v0.17.0** (2026-12-20). `CheckboxState` and `ProgressCookie` live in `IntertextCore`; `ListItem` has `checkbox`, `checkboxSpan`, and `progress`, `Heading` has `progress`, and all shift with incremental analysis. Both parsers read the checkbox after the marker and its spaces; it must be followed by a space or the line's end, so `[ ]Milk` stays text. org reads a cookie only as the first or last word of a heading title (before tags) or of an item's first line; a cookie in the middle stays text. A trailing cookie on an item's first line splits the line, and the paragraph's inlines are parsed in two parts so every position still counts from the source. The presentation hides checkbox and cookie bytes; an item's first block reaches back over its checkbox and a leading cookie, so a caret there snaps into the text like one inside `**`. `PresentationContainer.listItem` gained `checkbox`. `Workspace.toggleCheckbox(in:at:)` toggles the innermost checkbox item containing the offset and, in org files only, sets each ancestor checkbox from its direct children and recounts each cookie on the path, up to the heading the list is under, over direct children; percentages round down, as org's do. The result is one `SourceEdit` from the first changed byte to the last. `WorkspaceError` gained `unknownFile` and `noCheckbox`. Breaking: the new associated value of `.listItem` and the new `WorkspaceError` cases. The incremental-analysis property test now mixes in checkbox and cookie pieces. 250 source files, 3527 regions, 8316 lines, all at 100% coverage.

## Phase M: File tags and public plain text

Extends Phase B's metadata. Version 0.18.0.

`Metadata.fields` is a dictionary with lowercased keys, so a file with two `#+FILETAGS:` lines keeps only the last one, and the value stays one raw string.

Tasks:

- [x] `IntertextCore`: `tags: [String]` on `Metadata`, the merged tags of every org `#+FILETAGS:` line in source order, without colons; for Markdown, a front-matter `tags` value split on commas and trimmed
- [x] `IntertextCore`: move the `plainText` extension on `[Inline]` from `IntertextIndex` to `IntertextCore` and make it public, unchanged in behavior
- [x] `IntertextCore`: `public var plainText: String` on `Document`, the reader's text of all blocks in order, one block per line, code block bodies included, raw blocks left out

Tests: two `#+FILETAGS:` lines give the union of their tags in order; `IntertextIndex` behaves exactly as before, its tests unchanged; `Document.plainText` of an org note with a title keyword and the list `- [ ] Milk`, `- [X] Bread`, `- [ ] Potatoes, 2 kg` equals `Milk\nBread\nPotatoes, 2 kg` (the title lives in metadata).

Status: **done in v0.18.0** (2026-12-20). `Metadata.tags` holds the tags of every org `#+FILETAGS:` line, any case of the key, split on colons, trimmed of spaces and tabs, without empty ones or repeats, in source order; `fields["filetags"]` still keeps the last line's raw value. Markdown splits a front matter `tags` scalar on commas the same way; a YAML list there stays out, as before, with its note. Heading tags are not merged. `[Inline].plainText` moved unchanged from `IntertextIndex` to `IntertextCore` and is public. `Document.plainText` joins one line per block: heading titles, paragraphs, list item contents (nested too), quotes, table rows with tabs between cells, transclusion labels, and code and verbatim bodies without their final newline; raw blocks, thematic breaks, metadata, and empty lines are left out. 251 source files, 3559 regions, 8399 lines, all at 100% coverage.

## Phase N: Typography properties

Extends Phase A's style resolution. Version 0.19.0.

`TextStyle` holds only family, size, weight, line height, and tracking; `BlockStyle` only margins, indent, and transclusion display. Frontends also need figures, ligatures, alignment, and hyphenation per selector, for example hyphenated body text with old-style figures and code without ligatures or hyphenation.

Tasks:

- [x] `IntertextStyle`: `NumberStyle` (`.lining`, `.oldStyle`) and `ligatures: Bool` on `TextStyle` and `TextStyleOverrides`. Both inherit like the other text properties. Built-in default: `.lining`, `true`
- [x] `IntertextStyle`: `TextAlignment` (`.natural`, `.justified`) and `hyphenation: Bool` on `BlockStyle` and `BlockStyleOverrides`. They don't inherit, like the other block properties. Built-in default: `.natural`, `false`
- [x] `IntertextStyle`: document reserved family names in `TextStyle`'s DocC comment: `System` (default), `System Serif`, and `System Mono` name the platform's system designs, which frontends map themselves
- [x] extend `merging(_:)` and `applied(to:)`; update `StyledDocument` and `PresentationRun` tests

Tests: a theme rule on `.codeBlock` that turns ligatures off wins over a document rule that turns them on; a paragraph inside a list item does not inherit the list's alignment; existing themes resolve to the same values as before for every old property.

Status: **done in v0.19.0** (2026-12-20). `NumberStyle` (`.lining`, `.oldStyle`) and `ligatures` are text properties on `TextStyle` and `TextStyleOverrides` and inherit like family and size; built-in default `.lining`, `true`. `TextAlignment` (`.natural`, `.justified`) and `hyphenation` are block properties on `BlockStyle` and `BlockStyleOverrides` and, like margins, never inherit; default `.natural`, `false`. Both initializers take the new values with defaults, so existing themes and callers resolve as before. `TextStyle`'s DocC comment names the reserved families `System`, `System Serif`, and `System Mono`. Presentation runs and blocks carry the new values unchanged. 253 source files, 3567 regions, 8423 lines, all at 100% coverage.

## Phase O: Emphasis properties

Extends Phase N. Version 0.20.0.

Themes can select `.emphasis`, `.underline`, and `.strikethrough`, but `TextStyle` has no property they could set, so frontends can't tell emphasized text from plain text: an org `/italic/` paragraph presents like any other.

Tasks:

- [x] `IntertextStyle`: `italic`, `underline`, and `strikethrough` (`Bool`) on `TextStyle` and `TextStyleOverrides`. They inherit like the other text properties, so nested emphasis keeps them. Built-in default: off
- [x] extend `merging(_:)` and `applied(to:)`; test style resolution and presentation runs

Tests: with rules for the three selectors, `/a *b* c/ _d_ +e+` in org presents `a `, `b`, and ` c` italic, `d` underlined, and `e` struck through; a strong span inside emphasis stays italic; a rule can turn italic off again; themes without these rules resolve as before.

Status: **done in v0.20.0** (2026-12-20). `TextStyle` and `TextStyleOverrides` carry `italic`, `underline`, and `strikethrough`, inherited, off by default; every new initializer parameter has a default, so existing themes and callers resolve unchanged. Presentation runs carry them like every other text property. 253 source files, 3573 regions, 8441 lines, all at 100% coverage.

## Phase P: org tables

Extends the parsers of Phase 2. Version 0.21.0.

Table lines were unknown lines, one raw block each: their text was missing from `Document.plainText`, links in them were not indexed, and frontends could not tell cells apart.

Tasks:

- [x] `IntertextOrg`: `OrgTable` with rows, rules, and cells, each cell with its own inlines and span, at the top level and in list items
- [x] `IntertextCore`: `Table` with `TableRow` and `TableCell` instead of rows of strings; positions shift and plain text joins cells with tabs
- [x] `IntertextNormalize`: tables with their origins, by row and cell
- [x] `IntertextIndex`, `IntertextWorkspace`: links in cells are indexed, and excerpts count their text
- [x] `IntertextStyle`: a `.table` selector, whose text style the cells inherit
- [x] `IntertextPresentation`: `.table(rows:)` with one row per source line and the number of runs of each cell

Tests: rows and cells of awkward lines equal org-element's; origins of every cell point at its bytes; incremental updates equal a full analysis with table pieces mixed in.

Status: **done in v0.21.0** (2026-12-28). Breaking: `Table.rows`, the new associated value of `PresentationBlockKind.table`, and the new cases of `OrgNode` and `StyleSelector`. Left for later: Markdown tables, names and fragment IDs of tables, and formulas, which stay ordinary keyword lines. 260 source files, 3642 regions, 8620 lines, all at 100% coverage.

## Decisions to settle along the way

| Decision | Needed by |
|---|---|
| Slug algorithm in full | C |
| GitHub anchor behaviour with ID comments (manual check) | B, before relying on it in C |
| Analysis invalidation strategy | G (settled 2026-12-03: full reanalysis per revision, newest result wins); K (2026-12-03: segmented incremental analysis that must equal it) |
| Durable recovery storage | J (settled 2026-12-03: host-persisted `Codable` journal) |
| Minimum dependency deployment versions | the first phase that adds a dependency |
