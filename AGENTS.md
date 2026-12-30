# Project Instructions for AI Coding Agents

**Last updated:** 2026-12-30 (v0.23.1)

<!-- {preamble} -->

# ⚠️ Before You Start

Run `/init-session` at the beginning of each new session, OR read this entire file before proceeding.

**DO NOT** make code changes or commits until you have done one of the above.

<!-- {mission} -->

## Mission Statement

Intertext is a Swift 6 structured-document engine for org-mode and Markdown. It transforms
source documents into a loss-preserving syntax tree and a normalized semantic document model
that can power a highly customizable, typography-aware editor. It is not a Markdown editor,
an org-mode clone, or a graph-note app — its differentiators are source fidelity, precise
typography as user-controlled style rules (not parser-hardcoded), cross-document linking, and
referenceable fragments that other documents can transclude. See `Docs/intertext_software_design.md` for the full design.

The planned engine extension supports verbatim general text and standalone source code with
optional LSP analysis. These capabilities are architecture targets, not yet implemented.

Intertext is headless: it contains no terminal or graphical user interface (decided
2026-12-03). Editors built on it ("frontends") live outside this repository and own input,
layout, and rendering, so Intertext never has to choose a GUI toolkit. The staged
implementation plan in `Docs/intertext_software_design.md` uses Swift as the proposed default
and delivers a headless editing engine, starting with Milestone 2.

For resuming the editor/platform/IPC work, read
[`Docs/editor_foundation_handoff.md`](Docs/editor_foundation_handoff.md). It records the
2026-10-14 findings, the current repository state, validation limits, and continuation
steps; its dated dependency observations are not platform support guarantees. Its Linux,
Windows, and transport findings are kept for when that postponed work resumes.

## Technology Stack

- **Language:** Swift 6 (`swiftLanguageModes: [.v6]`)
- **Platform:** macOS 14+
- **Platform scope:** macOS only. Linux and Windows are postponed (decided 2026-12-03)
  because the typography requirements may not be met easily on other platforms' text
  stacks; they must be proven on macOS first. Dropping the frontends did not reopen this.
  All targets use only the Swift standard library and Foundation; AppKit, TextKit, and
  Core Text never appear in Intertext, so portability can be revisited. See "Platform scope" in
  `Docs/intertext_software_design.md`
- **Package Manager:** Swift Package Manager (`Package.swift`)
- **Name:** Intertext, renamed from Squid in v0.16.0 and from RedBook in v0.5.0. Earlier
  `UPDATES.md` entries keep the old names as history; the repository folder was renamed
  from `red-book` to `intertext` as well. The source-file markers carry the name:
  `intertext-id:` in code files, `#+ATTR_INTERTEXT:` and `:intertext-display` in org
- **Version:** tracked in `VERSION` at the repo root (see Semantic Versioning below)
- **Testing:** swift-testing, one test target per source target (13 of each as of v0.14.0) — see
  Testing below
- **Version Control:** Git (initialized 2026-08-28); remote `origin` is
  `git@github.com:heikopanjas/intertext.git`. `develop` is the default branch and receives all
  day-to-day commits and pushes; the remote-only `main` branch is reserved for releases
  (see CI and Releases below)
- **License:** MIT (see `LICENSE`)

## Session Protocol

When starting a new session, read this entire file and confirm you have
understood the project instructions before proceeding. Summarize the project
purpose and key conventions briefly. Do not make changes until you have
confirmed your understanding.

<!-- {principles} -->

## Primary Instructions

- Avoid making assumptions. If you need additional context to accurately answer the user, ask the user for the missing information. Be specific about which context you need.
- Always provide the name of the file in your response so the user knows where the code goes.
- Always break code up into modules and components so that it can be easily reused across the project.
- All code you write MUST be fully optimized. ‘Fully optimized’ includes maximizing algorithmic big-O efficiency for memory and runtime, following proper style conventions for the code, language (e.g. maximizing code reuse (DRY)), and no extra code beyond what is absolutely necessary to solve the problem the user provides (i.e. no technical debt). If the code is not fully optimized, you will be fined $100.

### Working Together

This file (`AGENTS.md`) is the primary instructions file for AI coding assistants working on this project. Agent-specific instruction files (such as `.github/copilot-instructions.md`, `CLAUDE.md`) reference this document, maintaining a single source of truth.

When initializing a session or analyzing the workspace, refer to instruction files in this order:

1. `AGENTS.md` (this file - primary instructions and single source of truth)
2. Agent-specific reference file (if present - points back to AGENTS.md)

The session initialization command lives in `.claude/commands/init-session.md`.
Repository skills (commit, update-log, versioning, and the Swift build, coding,
testing, and concurrency skills) live in `.claude/skills/`.

### Update Protocol (CRITICAL)

**PROACTIVELY update this file (`AGENTS.md`) as we work together.** Whenever you make a decision, choose a technology, establish a convention, or define a standard, you MUST update AGENTS.md immediately in the same response.

**Update ONLY this file (`AGENTS.md`)** when coding standards, conventions, or project decisions evolve. Do not modify agent-specific reference files unless the reference mechanism itself needs changes.

**When to update** (do this automatically, without being asked):

- Technology choices (build tools, languages, frameworks)
- Directory structure decisions
- Coding conventions and style guidelines
- Architecture decisions
- Naming conventions
- Build/test/deployment procedures

**How to update AGENTS.md:**

- Maintain the "Last updated" timestamp at the top
- Add content to the relevant section (Project Overview, Coding Standards, etc.)
- Log every change in the "Recent Updates & Decisions" log in `UPDATES.md` with:
  - Date (with time if multiple updates per day)
  - Brief description
  - Reasoning for the change
- New log entries go directly below the changelog marker in `UPDATES.md`, newest first; load the `recent-updates` skill for the full rules
- Preserve the AGENTS.md structure: title header → timestamp → main instructions

## Best Practices

### When Updating This Repository

1. **Maintain Consistency**: Keep code style consistent across the codebase
2. **Test First**: Write tests before implementing features when applicable
3. **Document Changes**: Update documentation when changing functionality
4. **Code Review**: Before asking for a commit, run `Scripts/coverage.sh` (all tests pass,
   100% line and region coverage) and review the diff against the `swift-coding-conventions`
   and `swift-testing-pro` skills. The maintainer reviews and approves every commit
5. **Date Changes**: Update the "Last updated" timestamp in this file when making changes
6. **Log Updates**: Add entries to the "Recent Updates & Decisions" log in `UPDATES.md`

### Development Guidelines

- **Two-layer AST:** keep the format-specific, loss-preserving syntax tree (e.g. `OrgSyntaxTree`,
  `MarkdownSyntaxTree`) separate from the normalized semantic AST (`Document`, `Block`, `Inline`)
- **Planned headless editing engine:** source storage, transactions, history, logical
  selections, revisioned analysis, source/presentation mappings, and style resolution
  belong to Intertext. Frontends, outside this repository, own input translation, key
  bindings, viewport state, wrapping, hit testing, rendering, and control-character
  escaping. Intertext APIs take and return logical source positions only, never display cells
  or glyph positions. Style resolution yields platform-neutral values; no
  `AttributedString` or toolkit conversion. Milestone 5 (frontend proofs) is removed;
  replay and property tests verify editing instead
- **Future cross-machine communication and performance:** keep session contracts asynchronous,
  versioned, and serializable, with source revisions, transaction acknowledgements, and
  resynchronization. Frontend layout and interaction must not depend on synchronous RPCs.
  The transport evaluation (gRPC, binary TCP, shared-memory-capable messaging) is
  postponed with Linux and Windows; the engine runs in-process until then. Transport
  selection stays separate from the engine language. Resolve files and language services
  in the backend workspace when the frontend runs on another machine.
- **Planned delivery sequence:** two tracks (decided 2026-12-03). The engine track comes
  first: Phase 4 style resolution, then Phase 5 index and links (starting with org
  property drawers and Markdown front matter), then Phase 6 fragments and transclusion.
  The editor track follows: Milestone 2 source storage, then editing sessions and mapped
  presentation, then optional LSP analysis. Milestone 7 connects the engine's index and transclusion services to live
  sessions and the host. Milestone 1 (Linux compatibility) is postponed. `IntertextText`
  exists since v0.10.0, `IntertextEditor` holds editing sessions since v0.11.0, and
  `IntertextPresentation` exists since v0.12.0, `IntertextCode` since v0.13.0, and `IntertextHost` since v0.14.0; `IntertextLSP` remains a proposal until implemented
  with a matching test target. Preserve
  current APIs where possible; prefer measured platform fixes over a language rewrite.
- **Incremental analysis** (implemented in v0.15.0, see Milestone 8 in
  `Docs/intertext_software_design.md`): `DocumentAnalyzer.update(_:to:through:)` must always
  equal `analyze(_:)` of the new text; `IncrementalAnalysisTests` checks that on random
  edits, so extend its piece lists when a parser learns a construct. Its correctness rests
  on three invariants. First, every parser read of lines goes through `LineReader.peek`,
  which records lookahead; reading `lines` directly past what was peeked breaks it.
  Second, a top-level parse loop depends only on the current line and what follows, except
  the start-of-document state (front matter, org's first-content drawer), which
  `resuming: true` skips. Third, normalization state crosses nodes only through what
  `Normalizer+Segments` knows (`carriesState`, `isHeader`); new cross-node state must be
  added there. Segment positions are relative to `PresentationSegment.base` and shift on
  read; never store absolute positions in a segment after analysis. Since v0.23.0 a snapshot
  keeps what it is based on (`SnapshotBasis`: text, format, theme) and its analyzer's
  `generation`, and `update` reuses nothing when one of them differs or when the text outside
  the reported changes isn't the same. The comparison is cheap because snapshots share their
  chunks (`TextSnapshot.isIdentical(in:to:in:)`). Anything new that shapes a presentation
  belongs in the basis, or, when it can't be compared, behind the generation
- **Live workspace and host contract** (implemented in v0.14.0, see Milestone 7 in
  `Docs/intertext_software_design.md`): `IntertextHost`'s `LiveWorkspace` is the only place that
  joins `Workspace` and `EditingSession`. Edits go through its `perform`/`apply` so they
  are journaled and marked in `pendingIndexUpdates`; the index changes only in
  `updateIndex()`. Engine edits become a `ChangeSet` via `changeSet(for:)`, with each
  transaction at the revision the workspace indexed, which is what makes stale plans fail
  in the session instead of corrupting text. Intertext never writes files or recovery data:
  the host reports disk content with its own `DiskVersion` tokens, writes `SaveRequest`s
  and `ClosedFileEdit`s, and persists `RecoveryJournal`s (decided 2026-12-03). Unsaved
  edits are never overwritten by a disk change; they become a `DiskConflict`. A conflict stays
  when the document is undone to its save point, and `close` indexes the conflict's text, the
  newest one known. Compare sources with `TextSnapshot.isIdentical(to:)` or `utf8`, never with
  `==`: strings are equal for two spellings of `é`, whose bytes and offsets differ. Calls into
  the session that can't fail after the checks before them use `try?` with an `if let`,
  so no unreachable `catch` breaks the coverage gate
- **Checkboxes and statistics cookies** (implemented in v0.17.0, see Phase L in
  `Docs/implementation_plan.md`): a checkbox counts only right after the list marker and its
  spaces and must be followed by a space or the line end; org cookies count only as the first
  or last word of a heading title or an item's first line. Both stay out of the text inlines,
  like `todoKeyword` and `tags`. When a trailing cookie splits an item's first line, the
  paragraph's inlines are parsed in two parts, before and after the cookie, never by joining
  text with a gap, so inline spans keep counting from the source. `toggleCheckbox(in:at:)`
  updates parents and cookies in org files only; Markdown task lists have no partial state
- **File tags and plain text** (implemented in v0.18.0, see Phase M in
  `Docs/implementation_plan.md`): `Metadata.fields` keeps one value per lowercased key, so
  anything that can repeat, like `#+FILETAGS:`, gets its own merged field (`Metadata.tags`),
  split at colons and white space as in org.
  `[Inline].plainText` lives in `IntertextCore` and is public; `IntertextIndex` uses it for
  slugs, titles, and labels, so changing it changes link resolution
- **Typography properties** (implemented in v0.19.0, see Phase N in
  `Docs/implementation_plan.md`): a new text property goes into `TextStyle`,
  `TextStyleOverrides.applied(to:)`, and `merging(_:)`, and inherits; a new block property goes
  into `BlockStyle` and its overrides and never inherits. Give new initializer parameters
  defaults, so existing themes resolve unchanged. Family names `System`, `System Serif`, and
  `System Mono` are reserved for the platform's system designs; Intertext never maps them.
  Since v0.20.0 (Phase O) text styles also carry `italic`, `underline`, and `strikethrough`,
  off by default and inherited; themes turn them on, usually for `.emphasis`, `.underline`, and
  `.strikethrough`, so the parser still decides only meaning and rules decide appearance
- **Text and code documents** (implemented in v0.13.0, see the planned extension and
  Rename and move in `Docs/intertext_software_design.md`): `SourceFormat.text` projects into
  one `Block.verbatim` and `.code` into one whole-file `CodeBlock`, both byte-exact,
  CRLF included, and always one block. Never infer structure from either. Symbols, token
  classifications, and analysis diagnostics are `IntertextCore` annotations over UTF-8 ranges
  of one revision (`SourceAnnotations`), tracked per kind by `AnnotationTracker`, never
  prose blocks or a universal programming-language AST. `IntertextCode` holds the
  `LanguageTable`, `CommentSyntax`, and `CodeHeader`: a `intertext-id:` marker counts only in
  the first line, or after a shebang and/or an encoding declaration, so reading it costs
  three lines. The workspace gives text and code files no provisional ID; a marker is
  inserted only through `createLink` or a move plan. A `ParsedSyntaxTree` switch needs
  `.text` and `.code` cases; `isProse` separates the formats that carry links
- **Planned optional LSP module:** isolate transport, server processes, capability
  negotiation, and document synchronization in `IntertextLSP`; keep `IntertextCore` independent
  of that module. Callers provide server/workspace configuration. Start with symbols,
  semantic tokens, and diagnostics; missing analysis must leave source content usable.
- **External coordinates and analysis revisions:** convert negotiated LSP positions through
  reusable maps for the exact source revision; never equate UTF-16 columns with grapheme
  columns or silently round external ranges to character boundaries. Prevent stale analysis
  from replacing current annotations. Temporary symbol ranges do not provide persistent
  fragment identity; durable references require a separate reconciliation policy.
- **Cross-document links** (implemented in v0.8.0, anchored moves across roots in v0.9.0,
  text/code identity still open; see
  "Cross-Document Links" in `Docs/intertext_software_design.md`). Layering: `Normalizer` parses
  each format's link syntax into a format-neutral `LinkAddress` (in `IntertextCore`, with
  `Link.destinationSpan`); `IntertextIndex` resolves addresses and never knows a format;
  `IntertextWorkspace` owns parsing files, ID-insertion edits, and move plans, the only code that
  writes format-specific text. Keep that split: no org or Markdown syntax in `IntertextIndex`.
  The index must stay equal to a from-scratch rebuild after any update sequence, and
  `IncrementalIndexTests` checks it; any new index state must keep that property and drop
  empty map entries. Design rules: a document's identity is a stable ID stored in the file
  (org file-level `:PROPERTIES:` drawer `:ID:`, Markdown front matter `id`); paths are only
  a lookup key. Files are indexed by `FileKey` (root plus path), separately from their
  optional `DocumentID`, so duplicate or missing IDs never collapse entries. IDs are
  printable, without whitespace, `[`, `]`, `<`, `>`, or `-->`. The index generates a UUID
  for a document without one and emits an insertion edit that the caller applies as
  routine maintenance; a present but unusable ID gets an error and no edit. Intertext never
  writes files and never asks a user anything.
  Path links resolve against the linking document's directory, exactly as written, and
  only inside its own workspace root; `id:` links resolve across all caller-supplied roots.
  Duplicate IDs produce warnings and `ambiguousID`, never automatic reassignment. One
  `LinkTarget` in `IntertextIndex` serves links and transclusions; `ReferenceTarget` and
  the `path` case go away. `DocumentLink` keeps the link's written address and its
  destination span, and `.anchor` records which anchor kind matched. The index keys links
  by address too, so an update re-resolves exactly the links whose address it changed.
  Rename/move returns a plan (path rewrites, `id:` conversions where a path can't follow,
  each with its reason and the post-move result if skipped); the caller picks what to
  apply. Conversions' ID insertions are collected once per file in `MovePlan.idInsertions`
  until Milestone 3 makes two-document edits one atomic change set. Anchored path links
  across roots convert to the matched heading's or block's ID, assigned once per element. Headings share the document ID namespace (org
  heading `:PROPERTIES:` drawer; Markdown `<!-- id: … -->` at the end of the heading line,
  removed from the title into `Heading.id`). Heading IDs are assigned only when a caller
  asks Intertext to create a link or transclusion to the heading. Text and code files carry
  an opt-in `intertext-id:` line comment, inserted only on request; plain text has no ID. `id:` links follow a heading across documents; anchor
  links (`#slug`, `::*Title`, `::#custom-id`, and `::name` for org `#+NAME:` blocks)
  resolve to `.anchor` and break on rename; the first match in document order wins, with
  no plain-text search fallback. An anchor without a path searches the linking document.
  As in org, an untyped org link is a path only when it starts with `/`, `./`, or `../`
- **Fragments and transclusion** (implemented in v0.9.0, see "Referenceable Fragments and
  Transclusion" in `Docs/intertext_software_design.md`). Model: `TransclusionBlock`,
  `TransclusionSelection`, and `TransclusionDisplayMode` live in `IntertextCore`
  (`Block.transclusion`); `Transclusion` in `IntertextReferences` is the resolved form.
  `Workspace.expand` re-parses the selected source slice in the target's format and takes
  the display mode from the caller; `Workspace.createLink` names targets with
  `LinkDestination` (`.document`, `.element`, `.listItem`, since a one-item list shares its
  item's span). ID insertion edits live in `Workspace+Identity.swift`. The Markdown inline
  parser recognizes only Intertext's two comment forms (`MarkdownCommentScanner`); every other
  HTML comment stays text. Design rules: a fragment is one whole block
  (paragraph, list, list item, code block, table, block quote), never a sub-block range.
  Fragment IDs join the shared ID namespace and are assigned on demand. org: affiliated
  keyword `#+ATTR_INTERTEXT: :id` above the element (org list items are not addressable on
  their own). Markdown: `<!-- id: … -->` inside a paragraph, inside a list item's own
  text (identifies the whole item), or on its own line directly above any block. The
  first release supports paragraphs, lists, list items, and code blocks; tables and block
  quotes follow their parsers. Transclusion options apply in a fixed order (content,
  only-contents, lines, nested expansion, display mode), and cycle detection tracks
  target identity, not documents. Transclusions use org-transclusion's `#+TRANSCLUDE:` in
  org and a link followed by `<!-- transclude … -->` in Markdown. They are always live (no
  stored copy), read-only where shown, styled by the showing document's theme, and expand
  nested transclusions up to a depth limit with cycle detection. The style engine picks
  the display mode unless the transclusion overrides it. Terminology: "transclusion" is
  this feature; "quote" means only the block quote construct (`Block.quote`)
- **Metadata and identity parsing** (implemented in v0.7.0): org keyword lines become
  `.keyword` nodes; affiliated ones (`#+NAME:`, `#+ATTR_…:`, `#+CAPTION:` and so on) are
  flagged `isAttachedToNextElement` only when directly above a paragraph, list, or source
  block. A property drawer is recognized only as the file's first non-blank lines
  (`.propertyDrawer`) or directly below a heading or its planning line, where the
  `OrgHeading` owns it and its `fullSpan` covers it; anywhere else drawer lines stay
  unknown. Markdown front matter (`.frontMatter`, always the first node) is a flat YAML
  subset read by `MarkdownFrontMatterParser`; anything outside it yields `nil` values or
  unrecognized lines, never a guess. Keywords, drawers, front matter, and planning lines
  never become blocks; `Normalizer` fills `Document.metadata` (lowercased keys, later
  wins), `Document.id`, and `Heading.id`, validating every ID with the package-level
  `StableIdentifier` and reporting unusable or repeated IDs as errors
- **Style cascade** (implemented in v0.6.0, see "Resolving overlapping rules" in
  `Docs/intertext_software_design.md`): `StyleRule` holds `TextStyleOverrides` and
  `BlockStyleOverrides` (all optional); `Theme.resolve(_:)` yields complete `TextStyle` and
  `BlockStyle` values in a `StyledDocument` that mirrors `Document` node for node, styles
  only. `Theme` merges same-selector rules once at construction. Rules set only the
  properties they name. Resolution
  goes defaults, `.document`, enclosing blocks outermost first, then enclosing inlines
  outermost first; the innermost setter wins, and among equal selectors the later rule
  wins. Text properties inherit; block properties don't
- **Source syntax ≠ document meaning ≠ visual appearance:** never let a parser hardcode font,
  size, weight, or spacing; the semantic model describes structure, the style engine decides
  rendering
- **Prefer value types:** `struct`/`enum` conforming to `Sendable` and `Equatable` for all public
  AST nodes; avoid existential node protocols (e.g. a `BlockNode` protocol) unless clearly needed
- **Hand-written parsers**, not parser combinators — org-mode's irregularity and Swift generic
  compile-time/allocation cost are the reasons
- **Explicit source locations:** use `SourceLocation`/`SourceSpan` (utf8 offset + line + column)
  rather than relying on `String.Index`
- Follow the module boundaries in `Package.swift`: `IntertextCore` has no dependencies; format
  parsers (`IntertextOrg`, `IntertextMarkdown`) depend only on `IntertextCore`; `IntertextNormalize`
  depends on both parsers plus `IntertextCore`; `IntertextStyle`/`IntertextIndex` depend only on
  `IntertextCore`; `IntertextReferences` depends on `IntertextIndex`; `IntertextEditor` sits on top and, since v0.11.0,
  also depends on `IntertextText`;
  `IntertextWorkspace` depends on the parsers, `IntertextNormalize`, and `IntertextIndex`;
  `IntertextText` and `IntertextCode` depend only on `IntertextCore`; `IntertextNormalize`,
  `IntertextWorkspace`, and `IntertextPresentation` also depend on `IntertextCode`; `IntertextHost`
  depends on `IntertextWorkspace`, `IntertextEditor`, `IntertextText`, `IntertextIndex`, and `IntertextCode`; `IntertextPresentation`
  depends on `IntertextCore`, `IntertextText`, `IntertextStyle`, both parsers, and `IntertextNormalize`. The `IntertextTextBenchmark` executable lives in
  `Benchmarks/`, measures org and Markdown with the same content (`Sample.all`; a new format belongs there too), lies outside the library product and the coverage gate, and is linted with
  `Sources` and `Tests`
- **Source storage** (implemented in v0.10.0, see Milestone 2 in
  `Docs/intertext_software_design.md`): `TextSnapshot` is a persistent AVL tree of `TextNode`s
  (`TextTree` holds the join-based operations; `join` is the only function that
  rebalances). Nodes are immutable final classes, so snapshots are `Sendable` values that
  share structure. Every node caches `TextMetrics` (UTF-8, UTF-16, line breaks, and whether
  its text starts with LF or ends with CR, so a CRLF split across chunks counts once).
  Chunks are slices of one buffer, about 2 KiB, never split a scalar, and may split a CRLF.
  `replacing` rewrites the chunks on both sides of its range with the new text, so chunks
  don't fragment. Offsets are UTF-8 and authoritative; every public read or conversion
  checks its input and returns `nil` rather than rounding. LSP positions may fall inside a
  grapheme cluster, `SourceLocation`s may not, and neither may fall between a CR and its
  LF. Lines are zero-based in `TextLine`, `TextPosition`, and `lineIndex(at:)`, one-based
  in `SourceLocation`. `TextSnapshotRandomTests` checks every query at every offset
  against `TextOracle` (a `String` plus `SourceScanner`) after each random edit, on
  8-byte chunks; keep it passing for any storage change, and rerun the benchmark when the
  tree or chunking changes
- **Editing sessions** (implemented in v0.11.0, see Milestone 3 in
  `Docs/intertext_software_design.md`): `EditingSession` is a value that owns documents,
  views, and `EditHistory`. Every mutation goes through `commit`, which applies all
  documents' replacements on copies and assigns them only when all succeed, then maps
  every view's selections; undo, redo, and cancelled composition reuse it. History keeps
  undo and redo stacks of action IDs per document; a change set's action sits on every
  stack it touched and undoes only while it is on top of all of them. An action that is lost, by
  closing a document, by a new edit after undo, or by the limits, goes through
  `EditHistory.invalidate`, which takes along everything that can't be replayed without it, in all
  documents; `SharedHistoryTests` checks random sequences against full texts. Grouping never reads
  a clock, so command replay is deterministic; keep it that way. A session never uses a revision
  twice (`firstRevision`), and a `SaveRequest` fits one `OpenFile.generation`, so stale work is
  rejected; anything new that is prepared for later needs one of the two. `Selection.map` walks
  replacements in text order with running offsets, so insertions sharing an offset keep
  their order. Grapheme caret steps live in `IntertextText` and segment a window that starts
  at a boundary known from two bytes (after a line terminator, between two ASCII
  characters) or at the line start; `TextSnapshotCharacterTests` checks them against
  `String` at every offset
- **Mapped presentation** (implemented in v0.12.0, see Milestone 4 in
  `Docs/intertext_software_design.md`): the normalizer returns `NormalizationResult.origins`,
  a `BlockOrigin` tree mirroring the document like `StyledDocument` does. Any normalizer
  change that alters text (trimming, line endings, indentation) must update the matching
  `markdownInlineOrigins`/`orgInlineOrigins` call or `lineOrigins`, and
  `OriginNormalizationTests` (via `OriginVerifier`) must keep passing: origins tile each
  text and point at the bytes it came from. `PresentationBuilder` flattens blocks and
  takes styles from `Theme.resolve`; decorations and block kinds hold no source positions,
  so `PresentationTracker` can diff blocks rebased to offset zero. Analysis is a full pass
  per revision (decided 2026-12-03); newer results win
- **Prose indentation:** both block parsers join paragraph lines raw, so `normalizeProse`
  drops the spaces and tabs that start each prose line (every line after the first, and
  the first when the text starts at column 1) and `proseOrigins` maps around them. Text
  that is only indentation becomes no inline at all, in both the inlines and their
  origins. Text after another inline keeps its leading spaces: it continues a line
- **Coverage-friendly code:** a dictionary `default:` argument, a `?? fallback`, or a
  `guard … else` whose fallback can never run leaves an uncovered region and fails the
  gate. Restructure instead (return an optional from a public query that can be empty,
  use optional chaining for in-place updates, iterate a dictionary's pairs). A throw at
  the end of a function after an `if` that returns through `try` isn't counted; use
  `guard … else { throw }`
- Implement org-mode and Markdown incrementally rather than full-format support up front.
  As of v0.2.0 (Phase 2), both `OrgParser`/`MarkdownParser` handle headings, paragraphs,
  inline links, and code blocks (`#+BEGIN_SRC`/fenced), plus a table-driven recognizer that
  routes lists, tables, block quotes, drawers, thematic breaks, and other unimplemented
  constructs to a lossless `.unknown`/`RawBlock` fallback rather than misreading them as
  paragraph text. As of v0.3.0, both inline parsers also handle emphasis/strong (org
  `*bold*`/`/italic/`/`_underline_`/`+strikethrough+`; Markdown `*em*`/`_em_`/`**strong**`/
  `__strong__`) and inline code (org `~code~`/`=verbatim=`; Markdown `` `code` ``), each
  recursively so emphasis can nest and contain links, while org's `~`/`=` and Markdown's
  code spans stay non-recursive and byte-exact. As of v0.4.0, both block parsers also
  handle lists — unordered (org `-`/`+`/indented `*`; Markdown `-`/`+`/`*`) and ordered
  (`\d+[.)]`, both formats) — recursively, so an item can nest sublists and its content can
  wrap across continuation lines, the same way emphasis nests. `Normalizer` maps both
  syntax trees into the shared `Document`, including these new list and inline cases. As of
  v0.21.0, org tables are nodes too (see below). Not yet implemented: images, Markdown tables. See
  `Docs/intertext_software_design.md` for the full target scope
- **List parsing invariants** (both `OrgBlockParser` and `MarkdownBlockParser`'s
  `parseList`/`parseListItem`): a marker character/delimiter change always ends the current
  list and starts a new one, but an ordered item's own written number never does — `1.`
  then `1.` and `5.` then `6.` both continue one list, so family comparison
  (`sameListFamily`) deliberately ignores the number even though it's carried on the same
  enum case (see the `ListMarkerMatch.Family` doc comment for why the number lives there
  and not in a sibling `Int?` field — the latter shape left an unreachable `?? 1` fallback
  under the coverage gate). An item's own paragraph text is built the same *raw, unstripped*
  way `consumeParagraph` already joins wrapped lines — never by stripping each continuation
  line's leading `contentIndent` before joining, which would reintroduce exactly the gaps
  that make "seed once, advance sequentially" invalid for the inline parser and silently
  misalign every inline span past an item's first physical line. A run of consecutive blank
  lines between items is looked ahead and decided on *atomically* (absorb the whole run or
  none of it) — deciding one blank line at a time fragments a single loose list into several.
  Markdown additionally needs two list-marker entry points, not one: an uncapped one for
  classifying a line already known to be inside a list item (nested markers sit past any
  top-level threshold), and a `<= 3`-leading-space-capped one (mirroring
  `fencedCodeBlockOpening`'s own cap) for deciding whether a *fresh* top-level list starts —
  reusing the capped version internally would silently break deep nesting and misroute
  continuation text into the unrelated `>= 4`-spaces-means-indented-code rule
- **org tables** (implemented in v0.21.0, `OrgBlockParser+Table`): consecutive lines starting with `|`
  are one `OrgTable`, at the top level and in list items when indented like the item's text. A
  line starting with `|-` is a rule whatever follows, and a bar always ends a cell, also inside a
  link or code. Checked against org-element, org 9.8.7; keep it so. Each cell's inlines are parsed
  as a region of its own. `.table` presentation blocks carry `PresentationTableRow`s, which count
  the runs of each cell instead of holding positions, so `PresentationTracker` can still compare
  moved blocks. Affiliated keywords don't attach to tables yet, since `Table` has no name or ID,
  and alignment cookies such as `<r>` stay ordinary cells for the frontend to read
- **Markdown emphasis matching is simplified, not CommonMark-spec-complete:** no full
  left/right-flanking delimiter-run algorithm or rule-of-three constraint — see
  `MarkdownInlineParser`'s doc comment for exactly what's covered. A run of 3 asterisks/
  underscores opens as strong (length 2) and leaves the remainder for the next iteration,
  which is what makes `***x***` nest strong containing emphasis without special-casing.
  A link is never allowed to nest inside its own label (`allowsLink: Bool` threaded through
  the parser) — org needs no such flag, since its label-boundary scan already excludes raw
  `[`. `Inline` gained `.underline`/`.strikethrough` cases beyond the design doc's listed
  enum for org's `_underline_`/`+strikethrough+`; `StyleSelector` gained matching
  `.emphasis`/`.strong`/`.underline`/`.strikethrough` cases alongside the existing
  `.inlineCode`, so a theme — not a parser — decides whether emphasis renders italic
- **Recursive delimiter parsing invariants** (both `OrgInlineParser` and `MarkdownInlineParser`):
  the closer test — does the cursor match a delimiter an enclosing call is waiting to
  close on — always runs *before* dispatch, since every marker recognized is also its own
  closer; dispatching first would make a nested call mistake its parent's closer for a
  fresh opener. A failed delimiter attempt never flushes or emits its own node — it
  restores the pre-attempt checkpoint and advances exactly one character, letting the
  delimiter fall into the surrounding text run, exactly like a failed link. Empty content
  fails the attempt (needed explicitly for Markdown, which has no rule preventing it;
  structurally impossible for org, whose "marker not immediately followed by the same
  marker" opener rule already guarantees it, so no separate empty-content branch exists
  there — adding one would be dead code under the coverage gate). Recursion depth is
  bounded by the closer test itself, not by a separate "already open" guard — by the time
  dispatch reaches a marker, the closer test guarantees that exact marker isn't already
  open, so such a guard is unreachable dead code; don't add one back
- **Scanning primitives live in `IntertextCore` at `package` access** (`SourceScanner`,
  `SourceLine`, `LineReader`), not `public` — they're shared parser plumbing, not shipped
  API. Widen to `public` only if an external consumer genuinely needs them; that direction is
  source-compatible, narrowing later is not
- **Seed, don't offset:** inline parsers (`OrgInlineParser`, `MarkdownInlineParser`) construct
  their scanner with `SourceScanner(regionText, startingAt: regionAbsoluteStart)` and only ever
  increment. Never build a `SourceLocation` by adding to another's `utf8Offset` — that's the
  one pattern change here from Phase 1
- **Excerpts** (since v0.23.0): one budget of grapheme clusters runs through a transclusion and
  everything nested in it, and `Workspace.truncated` expands a nested transclusion only when it
  gets there. Only code and verbatim text keep whole lines; a table is cut in the cell where the
  budget ends, and the later cells of that row stay as empty ones. A new block kind needs its
  own rule there, or it is kept whole
- **Links are written by `LinkSyntax` only** (since v0.22.0): it parses each link once and returns
  nothing when the format would read something else, so `createLink` can return `nil` and a move
  plan falls back to an ID. In org a target's brackets are escaped with a backslash
  (`OrgLinkEscape`) and a label ends at the first `]]`, checked against org 9.8.7. An ID is
  inserted only when the element, and nothing else, has it afterwards (`identifies`), and never
  when it is claimed already. New markers in code need `CodeHeader.markerInsertion(id:into:language:)`,
  which knows files whose first line has to stay first
- **Emphasis content is a region of its own:** in `OrgInlineParser`, a marker at the very start or end of
  another emphasis's content needs no white space or punctuation beside it, so `/*both*/` is bold
  italic, as in Emacs's org-element (checked against org 9.8.7)
- CRLF/CR line endings are normalized to `\n` in `Document` (prose and code text) by
  `Normalizer`; the syntax tree stays byte-exact. Checking for `\r` with `text.contains("\r")`
  is a real bug: `"\r\n"` is a single Swift `Character`, so Character-level substring search
  never matches a bare `"\r"` against it — use `text.utf8.contains(0x0D)` instead
- **`Sources/` and `Tests/` both follow the `swift-coding-conventions` skill's one-primary-type-
  per-file rule** (`Sources/` 264 files and `Tests/` 116 as of v0.23.0). Load that skill before writing, reviewing, or refactoring any
  Swift code in this repo, per Swift Coding Standards below
- **Swift Testing conventions** (from the `swift-testing-pro` skill, loaded alongside
  `swift-coding-conventions` for `Tests/` work): don't add `@Suite` to a test struct unless it
  needs a name or traits — any type containing `@Test` methods is automatically a suite; never
  negate a boolean inside `#expect`/`#require` (`#expect(!x)` breaks the macro's failure-message
  expansion — use `#expect(x == false)`); replace force-unwraps and `try!` in tests with
  `try #require(...)`, marking the test `throws`

### Security & Safety

- Never include API keys, tokens, or credentials in code
- Always require explicit human confirmation before commits
- Maintain conventional commit message standards
- Keep change history transparent through commit messages
- Treat every source document as untrusted input: parsers must never crash, hang, or
  lose bytes on malformed text — no force-unwraps or `try!` in `Sources/` (enforced by
  `.swift-format`), and fall back to `.unknown`/`RawBlock` rather than failing
- Intertext has no frontends; its docs must tell frontend authors that displayed source
  content needs control characters escaped so text is never interpreted as terminal
  commands
- Planned language servers are caller-configured executables; never launch a server or
  resolve a workspace path the caller did not configure
- Planned remote sessions require authenticated, encrypted connections and an explicit
  backend workspace identity before any file access

### Testing

- Unit tests: `Tests/<TargetName>Tests/`, one test target per source target — `IntertextCoreTests`,
  `IntertextOrgTests`, `IntertextMarkdownTests`, `IntertextNormalizeTests`, `IntertextStyleTests`,
  `IntertextIndexTests`, `IntertextReferencesTests`, `IntertextEditorTests`, `IntertextWorkspaceTests`, `IntertextTextTests`, `IntertextPresentationTests`, `IntertextCodeTests`, `IntertextHostTests` — each declared in
  `Package.swift` and mirroring its source target's dependencies
- Testing framework: **swift-testing** (`@Test`/`#expect`, parameterized with `@Test(arguments:)`)
  for all new tests, going forward. The original two cases in `Tests/IntertextCoreTests/DocumentTests.swift`
  are XCTest and are left as-is; both frameworks coexist in the same package with no extra dependency
- `#expect(...)` cannot directly wrap a call to a `mutating` method on a `var` — assign the
  result to a local `let` first, then `#expect` the local
- Run with `swift test`
- **Coverage goal: 100% line and region coverage across every `Sources/` target — achieved as
  of v0.2.0** and held through v0.23.0 (264 source files, 3793 regions, 8954 lines), tracked with `Scripts/coverage.sh` (wraps
  `swift test --enable-code-coverage` + `xcrun llvm-cov report` over every `.xctest` bundle).
  The script exits non-zero when the TOTAL row reports any missed region or line, so CI
  enforces the gate. It runs tests with `--no-parallel`: with parallel Swift Testing
  threads, non-atomic coverage counters lose increments and derived regions randomly read
  as uncovered. Don't remove the flag to speed it up.
  Region coverage is the stricter of the two metrics and the one to watch — a line with an
  uncovered branch still reports as a covered line. Unreachable defensive code should not be
  covered by contrived tests; prefer making the impossible state unrepresentable, or leave the
  branch visibly uncovered and justified in review. Keep the gate green: a new source target
  needs its test target created in the same change, not deferred

### Documentation

Documentation lives next to what it describes: API docs in the source, architecture in
`Docs/`, conventions in this file, history in `UPDATES.md`.

- Code comments: explain why, not what (see the `swift-coding-conventions` skill); record
  non-obvious invariants, such as the parser rules above, at the type that enforces them
- API documentation: DocC-style `///` comments on every public type and member, with a
  one-line summary and `- Parameters:`/`- Returns:`/`- Throws:` where they apply; no
  generated documentation site yet
- Design documentation: `Docs/intertext_software_design.md` is the architecture source of
  truth; update it when an architecture decision or milestone changes, and keep planned
  features clearly marked as not yet implemented
- Implementation plan: `Docs/implementation_plan.md` orders the work into lettered phases
  (A to K) with tasks and a shared definition of done. Work the phases in its order, tick
  tasks off as they land, and update it when the design changes the order or scope
- README updates: update `README.md` when features, supported formats, requirements, build
  or test commands, or the module layout change
- Changelog: maintained in `UPDATES.md` (see the `recent-updates` skill)

<!-- {languages} -->

## Swift Coding Standards

Load the `swift-coding-conventions` skill before writing, reviewing, or refactoring Swift code.
Load the `swift-build-commands` skill when building or running the project.

Sources must also compile under Xcode's build system, which apps built with XcodeGen or Xcode use, not only under `swift build`. Its type checker can reject expressions the command line accepts, such as an `Array` plus `ArraySlice` sum without an explicit type; check with `xcodebuild -scheme Intertext-Package -destination 'platform=macOS,arch=arm64' build` when in doubt.

Formatting follows `.swift-format` and is enforced by CI. Before asking for a commit, run
`swift format format --in-place --recursive Sources Tests Benchmarks Package.swift`, then confirm
`swift format lint --strict --recursive Sources Tests Benchmarks Package.swift` reports nothing.

<!-- {integration} -->

## CI and Releases

GitHub Actions workflows live in `.github/workflows/`:

- `checks.yml` is a reusable workflow (`workflow_call`) with two jobs on `macos-26`: strict
  `swift-format` lint, and `Scripts/coverage.sh` (tests plus the 100% coverage gate) followed
  by a release-configuration build. Both other workflows call it, so checks are defined once
- `build.yml` runs the checks on pushes and pull requests for `develop` and `feature/**`.
  After a push to `develop` passes, it publishes a GitHub prerelease tagged
  `v<VERSION>-pre.<run number>`, with notes listing the commits since the last release. It
  skips the prerelease with a notice when `v<VERSION>` is already released, because such a
  prerelease would sort before the existing release
- `release.yml` runs the checks on pull requests into `main` and validates that
  `v<VERSION>` is not yet tagged. After a merge to `main`, it publishes release
  `v<VERSION>` targeting the merge commit, with notes listing the commits since the
  previous release. A rerun is safe only when the existing tag points at the same commit

Release process:

1. On `develop`, set `VERSION` to the release version (see Semantic Versioning) and log it
   in `UPDATES.md`
2. Open a pull request from `develop` into `main`; the release workflow validates it
3. Merge it; the workflow tags and publishes `v<VERSION>`, which SwiftPM consumers resolve
4. **Post-release bump (agent's job, not the maintainer's):** before every commit on
   `develop`, run `git fetch --tags origin` and check whether `v<VERSION>` exists. If it
   does, that commit must also bump `VERSION`, even when it only changes documentation or CI.
   Choose PATCH, MINOR, or MAJOR with the `semantic-versioning` skill from what the commit
   changes, and log the bump in `UPDATES.md`. The first such commit after a release also
   updates the `README.md` installation snippet to
   `.upToNextMinor(from: "<released version>")` (or `.upToNextMajor` from 1.0 on). This
   keeps `VERSION` ahead of the latest release, so `develop` prereleases resume

Release tags use the `v` prefix, matching the maintainer's other repositories; SwiftPM
accepts it. Published tags are immutable — never move, delete, or reuse one; a fix after a
release needs a new version. Agents never push to `main` or create release tags by hand.

## Commit Protocol

- **NEVER commit automatically** — always wait for explicit user confirmation
- Stage changes, write a conventional commits message (max 50-char subject, 72-char body lines), then commit
- Load the `git-workflow` skill for the full message format, character limits, and examples before committing
- Never add co-authorship trailers or any attribution naming an AI coding agent to commit messages

## Recent Updates & Decisions

Project decisions and notable changes are logged in `UPDATES.md`, below its changelog marker. The log is append-only: add new entries at the top, never edit or delete existing ones, and keep the "Last updated" timestamp in `AGENTS.md` in sync. Load the `recent-updates` skill for the entry format and full rules.

## Semantic Versioning

Automatically bump the project version after every code change and include it in the same commit. Load the `semantic-versioning` skill for the full PATCH/MINOR/MAJOR decision rules.
