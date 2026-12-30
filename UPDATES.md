# Recent Updates & Decisions

This file is the append-only log of project decisions and notable changes, maintained by coding agents following the `recent-updates` skill. Everything below the marker line is user-owned history: slopctl never overwrites it during init or merge.

<!-- {changelog} -->

### 2026-12-30 (v0.23.1, org in the benchmark)

- `IntertextTextBenchmark` measures org beside markdown: the same content in both, and a document
  like the notes of internote, which only has org. until now nobody knew how fast org is
- org is 10 to 25% faster than markdown in every stage; no change was needed
- 10 kib are measured too, since most notes are about that small
- the benchmark fails when an update replaces more than the one block that was typed in
- version bump: 0.23.0 to 0.23.1 (PATCH - benchmark only)

### 2026-12-30 (v0.23.0, checked updates and excerpts)

- findings f21 to f24, f36 and f52 of the review of 2026-12-29 in internote
- f21: an update no longer keeps blocks of another theme or format. what a transclusion shows
  can't be compared, so an analyzer has a `generation` that its owner advances; the tracker takes
  a newer generation of the same revision, but never an older text
- f22: an update compares the text around the reported changes with the snapshot's instead of
  trusting them. a token that only the document hands out was the other choice; this one needs no
  new api and also covers changes a host puts together itself. a typed character takes as long
  as before (1.5 ms for 1 MiB)
- f23: a position with the largest number there is means the end of the line. it crashed before
- f24: plain text drops one line end of code and verbatim text, crlf and cr too
- f36: an excerpt cuts tables, in the cell where its length is used up, and the rest of that row
  stays empty so it keeps its columns. transclusions behind the end aren't expanded anymore
- f52: the tests apply edits with one helper that has no nested `#require`, and a test shows that
  it fails for an edit that doesn't fit. no warnings with swift 6.2.4 and 6.4.4
- coverage stays at 100% (264 source files, 3793 regions, 8954 lines)
- version bump: 0.22.0 to 0.23.0 (MINOR - new public api `generation`)

### 2026-12-30 (v0.22.0, stale work, carets and links)

- findings f14 to f18, f27, f30, f33 and f34 of the review of 2026-12-29 in internote
- f14: a document opens past every revision a closed one had, so an edit prepared for an earlier
  opening of the same file is stale; one number for the whole session is enough and costs nothing
- f15: a recovery journal opens only the file it belongs to
- f16: a save request counts once, and only while nothing newer was reported about the file;
  `didSave` says whether it did. breaking: `SaveRequest` has no public initializer anymore, since a
  request made elsewhere can't say which state of the file it is for
- f17: redo brings back normalized carets, so two that became one don't type twice
- f18: an edit never leaves a caret inside a character; `deletionRange` no longer has to merge
- f27: file tags are split at white space too, as org does
- f30: no id is written into a heading or block that then wouldn't have it, or that is taken
- f33: links are parsed once before they are written. org labels may have single brackets and paths
  escaped ones, as in org 9.8.7; before, such links weren't read at all. a path org can't write,
  with two colons in it, becomes an id link in a move
- f34: no new id marker above php, a swift tools version, docker's directives or a tex format line
- `[[]]` is no link anymore, as in org
- new public api for apps that write or compare on their own: `OrgLinkEscape`, `DocumentIndex.ids`
  and `TextReplacement.difference(from:to:)`; internote needs them for links and merging
- coverage stays at 100% (262 source files, 3751 regions, 8832 lines)
- version bump: 0.21.2 to 0.22.0 (MINOR - changed public api and what files mean, before 1.0)

### 2026-12-30 (v0.21.2, exact bytes and conflicts)

- fixed: an edit that only changes how a character is spelled, such as `é` as one scalar or as two,
  counted as no edit, and such a change on disk as no change, so it was never saved or shown;
  swift's `==` on strings takes both for equal, `TextSnapshot.isIdentical(to:)` compares bytes
- `PresentationRun` compares its text the same way, since its origins count bytes; before, an
  update could leave out a block whose offsets had changed
- fixed: closing a document with a pending conflict indexed the text from before the conflict; now
  it indexes the conflict's text, the newest one known
- documented that a conflict stays when the document is undone to its saved text, and that the host
  settles it by taking the file; doing that inside an undo would surprise the caller
- rationale: findings f07 and f08 of the review of 2026-12-29 in internote
- audited too: differences, journals and the index already work on bytes or are replaced whole;
  names, ids and titles keep comparing with `==`
- no public api changed; coverage stays at 100% (260 source files, 3653 regions, 8652 lines)
- version bump: 0.21.1 to 0.21.2 (PATCH - bug fixes)

### 2026-12-29 (v0.21.1, 22:50 CET, contiguous shared history)

- fixed: undo could take back the wrong text after a document that shared an action was closed; the
  shared action left the stacks, and the older steps below it kept offsets that no longer fit
- the same happened to redo steps after a new edit in one of the documents, and after the limits
  dropped an action that was undone
- an action that is lost now takes along everything that can't be replayed without it, in all
  documents; independent actions stay, and undo offers less instead of something wrong
- rationale: finding f13 of the review of 2026-12-29 in internote, which blocked a release
- no check of the text before a replay: every change goes through `commit`, so the stacks always fit
  it, which 40 random sequences compare with full texts
- no public api changed; coverage stays at 100% (260 source files, 3646 regions, 8636 lines)
- version bump: 0.21.0 to 0.21.1 (PATCH - bug fix)

### 2026-12-28 (v0.21.0, 14:08 CET, phase p org tables)

- implemented phase p: org tables are nodes with rows, rules, and cells whose content is parsed like
  that of a paragraph, at the top level and in list items; before, every table line was a raw block
- rationale: text in tables was missing from the plain text used for search, links in them were not
  indexed or rewritten by moves, and frontends could not lay out columns
- rows and cells of awkward lines are those of emacs's org-element, org 9.8.7
- presentation blocks count the runs of each cell instead of holding positions, so blocks an edit
  only moved still compare equal; the random edits of the incremental tests now include tables
- a new `.table` style selector; cells inherit its text style
- breaking: `Table.rows` holds `TableRow`s instead of strings, `PresentationBlockKind.table` has its
  rows, and `OrgNode` and `StyleSelector` have a new case each
- left for later: markdown tables, names and ids of tables, and formulas
- coverage stays at 100% (260 source files, 3642 regions, 8620 lines)
- version bump: 0.20.1 to 0.21.0 (MINOR - new and changed public api before 1.0)

### 2026-12-27 (v0.20.1, 18:43 CET, touching emphasis markers)

- fixed: emphasis and literals whose markers touch the ones around them, such as `/*both*/`,
  `_/*x*/_`, or `/~code~/`, were read as the outer one with the inner markers as text; org reads
  the content of emphasis as a region of its own, where a marker may stand at the start and end
- rationale: found in internote, where a word can't be bold and italic without this
- the expected spans in the new tests come from emacs's org-element, org 9.8.7
- coverage stays at 100% (253 source files, 3573 regions, 8441 lines)
- version bump: 0.20.0 to 0.20.1 (PATCH - bug fix)

### 2026-12-20 (v0.20.0, 23:34 CET, phase o emphasis properties)

- implemented phase o: `italic`, `underline`, and `strikethrough` on `TextStyle` and
  `TextStyleOverrides`, inherited like the other text properties, off by default
- rationale: themes could select emphasis, underline, and strikethrough but had no property to
  set, so frontends couldn't tell an org `/italic/` paragraph from plain text; found in
  internote, whose notes showed `/.../` without italics
- every new parameter has a default, so existing themes resolve to the same values; tests
  cover nested emphasis keeping italic, rules turning a property off again, and org runs
  carrying the three properties
- coverage stays at 100% (253 source files, 3573 regions, 8441 lines)
- version bump: 0.19.0 to 0.20.0 (MINOR - new public api before 1.0)

### 2026-12-20 (v0.19.0, 19:39 CET, phase n typography properties)

- implemented phase n: `NumberStyle` (lining or old-style figures) and `ligatures` on
  `TextStyle` and `TextStyleOverrides`, inherited like the other text properties, defaults
  lining and on
- `TextAlignment` (natural or justified) and `hyphenation` on `BlockStyle` and
  `BlockStyleOverrides`, not inherited, defaults natural and off
- `TextStyle` documents the reserved family names `System`, `System Serif`, and `System Mono`
- every new parameter has a default, so existing themes resolve to the same values; tests
  cover a code block rule turning ligatures off under a document rule, a paragraph in a list
  not inheriting the list's alignment, and presentation runs carrying the new values
- rationale: frontends need figures, ligatures, alignment, and hyphenation per selector, such
  as hyphenated body text with old-style figures and code without ligatures
- coverage stays at 100% (253 source files, 3567 regions, 8423 lines)
- version bump: 0.18.0 to 0.19.0 (MINOR - new public api before 1.0)

### 2026-12-20 (v0.18.0, 18:03 CET, phase m file tags and plain text)

- implemented phase m: `Metadata.tags` merges the tags of every org `#+FILETAGS:` line in
  source order, without colons, spaces, empty tags, or repeats; markdown splits a front
  matter `tags` scalar on commas the same way; heading tags are not merged
- `[Inline].plainText` moved unchanged from `IntertextIndex` to `IntertextCore` and is now
  public; the index tests pass unchanged
- `Document.plainText` gives the reader's text, one line per block, with code and verbatim
  bodies included and raw blocks, thematic breaks, metadata, and empty lines left out
- rationale: hosts index file tags and full text for search without walking the document
  themselves; `fields` keeps only the last of a repeated keyword
- coverage stays at 100% (251 source files, 3559 regions, 8399 lines)
- version bump: 0.17.0 to 0.18.0 (MINOR - new public api)

### 2026-12-20 (v0.17.0, 17:59 CET, phase l checkboxes and statistics cookies)

- added phases l, m, and n to `Docs/implementation_plan.md`: checkboxes and progress
  cookies, file tags and public plain text, and typography properties in styles
- implemented phase l: `CheckboxState` and `ProgressCookie` in `IntertextCore`; `ListItem`
  gained `checkbox`, `checkboxSpan`, and `progress`, `Heading` gained `progress`, and both
  shift with incremental analysis
- the org parser reads `[ ]`, `[X]`, `[x]`, `[-]` after a list marker and cookies as the
  first or last word of heading titles and item first lines; the markdown parser reads
  github task lists; checkbox and cookie bytes stay out of the text and round trips stay
  exact
- a trailing cookie on an item's first line splits the paragraph's inline parse in two, so
  inline spans keep counting from the source
- the presentation adds `checkbox` to `PresentationContainer.listItem`, hides the bytes, and
  extends an item's first block back over its checkbox and a leading cookie, so a caret
  there snaps into the text as inside `**`
- `Workspace.toggleCheckbox(in:at:)` returns one edit that toggles the innermost checkbox
  item at an offset and, in org files, sets parent checkboxes from their direct children and
  recounts every cookie up to the heading; `WorkspaceError` gained `unknownFile` and
  `noCheckbox`; a host test applies and undoes the toggle as one change set
- the incremental analysis property test mixes in checkbox and cookie pieces; coverage stays
  at 100% (250 source files, 3527 regions, 8316 lines)
- breaking: `PresentationContainer.listItem` has a new associated value and `WorkspaceError`
  has new cases
- version bump: 0.16.1 to 0.17.0 (MINOR - new api and breaking changes before 1.0)

### 2026-12-20 (v0.16.1, 16:51 CET, compile under xcode's build system)

- `DocumentAnalyzer+Update.swift` gave the spliced segment array an explicit
  `[PresentationSegment]` type and wrapped the trailing slice in `Array(...)`
- rationale: `xcodebuild`, which apps built with XcodeGen use for their package
  dependencies, rejected the untyped `Array` plus `ArraySlice` sum as ambiguous, while
  `swift build` accepted it; the internote app could not build intertext at all
- `AGENTS.md` notes that sources must compile under xcode's build system too, with the
  `xcodebuild` command to check it; behavior is unchanged and coverage stays at 100%
- version bump: 0.16.0 to 0.16.1 (PATCH - build fix, no API change)

### 2026-12-20 (v0.16.0, 15:56 CET, rename project to intertext)

- renamed the package and library product from `Squid` to `Intertext`, every source and
  test target from `Squid*` to `Intertext*` (for example `IntertextCore`,
  `IntertextOrgTests`), the `IntertextTextBenchmark` executable, and their directories
- renamed `Docs/squid_software_design.md` to `Docs/intertext_software_design.md` and
  replaced the name in `AGENTS.md`, `README.md`, the docs, the workflows' release titles,
  `Scripts/coverage.sh`, and all imports
- the source-file markers follow the name: `squid-id:` becomes `intertext-id:`,
  `#+ATTR_SQUID:` becomes `#+ATTR_INTERTEXT:`, and `:squid-display` becomes
  `:intertext-display`; files that use the old markers lose those IDs and options. Two
  tests' expected offsets moved by the marker's 4 extra bytes
- the github repository is now `heikopanjas/intertext`; `origin` and the readme's
  installation url point there
- earlier log entries keep the old names as history; the maintainer renamed the
  repository folder from `red-book` to `intertext`; `AGENTS.md` records the names under
  technology stack
- rationale: the maintainer renamed the project and its github repository
- version bump: 0.15.0 to 0.16.0 (MINOR - breaking rename of every module and of the
  source markers; pre-1.0, so the breaking change bumps MINOR)

### 2026-12-03 (v0.15.0, 21:52 CET, phase k incremental analysis and delivery gates)

- implemented phase k of `Docs/implementation_plan.md` (milestone 8): the benchmark times
  parse, normalize, style, and flatten separately, plus a deterministic typing trace and
  presentation position mapping on documented hardware (apple m3 max, release build)
- measured full analysis of 1 mib at 325 ms (parse 171, normalize 103, style 10, flatten
  46), so no faster full pass could meet the 16 ms target
- decided with the maintainer: segmented incremental analysis; rationale: it meets the
  target without changing languages or storage, and full analysis stays the baseline every
  update must equal
- parsers record each top-level group's lookahead through `LineReader`, and restart at any
  group boundary after the document's first content; the normalizer joins groups into
  segments that share no state and normalizes each on its own
- `PresentationSnapshot` stores segments with relative positions; `blockCount` and
  `block(at:)` read single blocks, while `blocks`, `content`, and `diagnostics` are built
  on each read; diagnostics now come segment by segment
- new `DocumentAnalyzer.update(_:to:through:)` reparses from the first segment whose
  lookahead reaches the change until the parse meets the old segments again, and falls
  back to full analysis for header edits, the first segment, and non-org, non-markdown
  formats; `PresentationTracker` takes the replaced blocks from the update
- result: a typed character in the middle of 1 mib reaches an updated presentation in
  1.12 ms median, 1.27 ms p95; segmented full analysis costs about 8% more (352 ms)
- added a seeded property test against full analysis, a concurrency test, and
  `Docs/api_review.md` with the api compatibility review and draft first-release notes
- version bump: 0.14.0 to 0.15.0 (MINOR - new api, and snapshot storage changes allowed
  before 1.0)

### 2026-12-03 (v0.14.0, 20:30 CET, phase j live workspace and host contract)

- implemented phase j of `Docs/implementation_plan.md` (milestone 7): new `SquidHost`
  target with `LiveWorkspace`, which keeps a `Workspace` and an `EditingSession`
  together and maps urls to `FileKey`s through named `WorkspaceRoot`s
- edits through the live workspace are journaled and wait in `pendingIndexUpdates`
  until `updateIndex()`; rationale: reparsing a large file on every keystroke is the
  host's choice, and an index behind the session is safe because change sets carry the
  indexed revision
- `changeSet(for:)` turns workspace edits into one transaction per open document at the
  indexed revision and one `ClosedFileEdit` per closed file at the indexed `DiskVersion`;
  the session rejects stale transactions, so stale ranges never reach current text
- host contract: `fileChanged`, `fileRemoved`, `saveRequest`, `didSave`, `isDirty`, and
  `resolveConflict`; a clean document reloads one minimal change, unsaved edits are
  never overwritten and become a `DiskConflict`
- decided durable recovery storage: a `Codable` `RecoveryJournal` per open document
  (sha-256 digest of the base text plus the edits since), persisted by the host and
  replayed by `open(_:text:version:recovering:)`; rationale: squid stays headless and the
  host already owns all file access
- code and plain text excerpts keep whole lines; rationale: the milestone asks for exact
  layout, and cutting mid-line changed it
- fixed: a presentation expanded transclusions inside transcluded content from the
  showing document, which resolved them against the wrong file and could recurse without
  end; they now show as their link line
- `Workspace` gained public `parse(_:as:)` and `update(file:tree:)`, and
  `ParsedSyntaxTree` public `format`, `language`, and `reparsed(_:)`; `TextReplacement`
  and `SourceRevision` are `Codable`
- version bump: 0.13.0 to 0.14.0 (MINOR - new api)

### 2026-12-03 (v0.13.0, 19:51 CET, phase h text and code documents)

- implemented phase h of `Docs/implementation_plan.md`: `SourceFormat` gained `.text` and
  `.code`; `Normalizer().normalize(text:)` projects plain text into one new
  `Block.verbatim` and `normalize(code:language:)` projects code into one whole-file
  `CodeBlock`, with a `.verbatim` style selector and presentation kind
- decided both projections keep the source byte for byte, crlf included, and always have
  one block; rationale: the design asks for verbatim content and exact round trips, and an
  empty file still needs a place for the caret
- new `SquidCode` target: `LanguageTable` (built-in languages by extension and file name,
  plain text extensions, extended by appending), `CommentSyntax` (prefix and optional
  suffix, so css and html can carry a marker), and `CodeHeader`, which reads the
  `squid-id:` marker from the first three lines and builds the insertion edit
- the marker counts on the first line, or after a shebang, an encoding declaration, or
  both; rationale: those lines must stay first in their languages, and reading three lines
  keeps the cost independent of file size
- annotation models live in `SquidCore`, not `SquidCode`: `SourceAnnotations`,
  `SymbolOutline` (hierarchical or flat, never rebuilt), `TokenClassification`,
  `AnalysisDiagnostic`, and `AnnotationTracker`; rationale: the design's module
  boundaries put annotations in the core so a later lsp module needs no code-file identity
- the tracker keeps symbols, tokens, and diagnostics apart and accepts answers for the
  same or a newer revision; rationale: analyses deliver them separately, and a server may
  report again for the same revision
- `Workspace` reads text and code files, indexes them by key and by marker id, gives them
  no provisional id, and inserts a marker only for `createLink` or a move plan; links can
  only be inserted into org and markdown files; `.txt` no longer throws
  `unsupportedFormat`, other unknown extensions still do
- `DiagnosticSeverity` is now `Hashable`; `SourceLine.split` takes an optional line limit
- version bump: 0.12.0 to 0.13.0 (MINOR - new api; new enum cases are source-breaking for
  exhaustive switches, which pre-1.0 minor bumps allow)

### 2026-12-03 (v0.12.0, 18:46 CET, prose line indentation)

- fixed prose keeping the indentation of its lines: a list item's continuation
  paragraph normalized to `"  more"`, and wrapped or indented paragraph lines kept their
  leading spaces, in both org and markdown
- the normalizer now drops the spaces and tabs that start each prose line; the syntax
  trees stay byte-exact, and origin maps show the dropped bytes as gaps
- text that is only indentation, such as the spaces before `*a*` on an indented line,
  becomes no inline instead of an empty text inline
- rationale: line indentation in prose is layout, not content, and commonmark strips it
  too; stripping in the parsers would misalign inline spans, so the fix sits in
  normalization where origins can follow it
- full markdown analysis now takes 29.0 ms for 100 KiB and 315.9 ms for 1 MiB (median),
  up from 27.7 and 299.7; single-line text without indentation skips the rebuild
- version stays 0.12.0: phase g isn't committed yet, so the fix ships with it

### 2026-12-03 (v0.12.0, 17:16 CET, phase g mapped presentation)

- implemented phase g of `Docs/implementation_plan.md` (milestone 4): new
  `SquidPresentation` target with `DocumentAnalyzer`, `PresentationSnapshot`,
  `PresentationBlock`, `PresentationRun`, `RunDecoration`, `PresentationContainer`,
  position mapping with `MappingAffinity`, `PresentationTracker`, and `PresentationUpdate`
- the normalizer now returns `NormalizationResult.origins`; `TextOrigin`, `InlineOrigin`,
  and `BlockOrigin` live in `SquidCore`, and `Document` is unchanged
- rationale: the design keeps source positions beside normalization instead of in the
  semantic model, so equal org and markdown documents stay equal
- decided the analysis invalidation strategy: every revision is analyzed again in full,
  and a result replaces the shown one only when it is newer
- rationale: full analysis is the correctness baseline the plan asks for; incremental
  work waits for measurements
- `SquidPresentation` also depends on the parsers and `SquidNormalize`, because the
  analysis adapter lives in it
- benchmark: full analysis takes about 28 ms for 100 kib and 300 ms for 1 mib of
  structured markdown, so the 16 ms edit target in phase k needs incremental analysis
- version bump: 0.11.0 to 0.12.0 (MINOR - new target and public api)

### 2026-12-03 (v0.11.0, 17:00 CET, phase f editing sessions)

- implemented phase f of `Docs/implementation_plan.md` (milestone 3): `EditingSession` in
  `SquidEditor` with `EditCommand`, `Transaction`, `DocumentChange`, `EditHistory`,
  `HistoryLimit`, `Selection`, `EditorView`, and `EditError`; `SquidEditor` now depends on
  `SquidText`
- added to `SquidText`: `TextReplacement`, `TextChange`, multi-range `replacing` and
  `SourceDocument.replace` that return the inverse, grapheme-cluster `characterBoundary`
  lookups, and `TextEditError.overlappingReplacements`
- undo stacks are per document; a change set across documents undoes as one action only
  while it is the latest action in each of them
- rationale: undo in one file should never revert typing in another, and a cross-file
  action that can't undo everywhere must not undo anywhere
- typing, deletion, and composition grouping use explicit boundaries, no clock, so
  replaying commands reproduces history exactly
- caret steps segment a small window from a boundary known from two bytes, so they cost
  about 1 microsecond even on a 1 mib line; the benchmark gained a caret step column
- `SourceEdit` docs now point to transactions instead of the interim contract
- note: the v0.10.0 entry below gives 19:10 cet, but phase e was committed at 16:43; the
  system clock read 17:00 cet when this entry was written
- version bump: 0.10.0 to 0.11.0 (MINOR - new public api, and a new case in
  `TextEditError`, allowed before 1.0)

### 2026-12-03 (v0.10.0, 19:10 CET, phase e source storage)

- implemented phase e of `Docs/implementation_plan.md` (milestone 2): new `SquidText`
  target with `TextSnapshot`, `SourceDocument`, `TextLine`, `TextPosition`,
  `PositionEncoding`, and `TextEditError`; `SourceRevision` and `SourceIdentity` added to
  `SquidCore`
- storage is a persistent avl tree of about 2 kib chunks with cached utf-8, utf-16, and
  line-break counts; edits rewrite the chunks next to their range with the new text
- rationale: immutable nodes make snapshots free and thread-safe, and rewriting neighbor
  chunks instead of keeping append-buffer pieces stops typing from fragmenting the tree
  at the cost of copying a few kib per edit
- conversions for `SourceLocation` and lsp utf-8 and utf-16 positions are checked and
  return nil instead of rounding; lsp positions past a line end clamp to it, as the spec says
- added the `SquidTextBenchmark` executable in `Benchmarks/`; ci lint now covers it.
  baseline recorded in the plan: about 7 to 9 microseconds per edit from 100 kib to 10 mib
- version bump: 0.9.0 to 0.10.0 (MINOR - new public api)

### 2026-12-03 (v0.9.0, 17:55 CET, serialized coverage runs)

- `Scripts/coverage.sh` now runs `swift test --no-parallel`
- rationale: with parallel swift testing threads, llvm's non-atomic coverage counters
  occasionally lost an increment, and regions whose count is derived by subtraction read
  as zero, so the 100% gate failed at random on unchanged code; four serialized runs in a
  row were stable, while passing `-instrprof-atomic-counter-update-all` through `swiftc`
  didn't fix it
- version remains 0.9.0: tooling only

### 2026-12-03 (v0.9.0, 17:40 CET, phase d fragments and transclusion)

- implemented phase d of `Docs/implementation_plan.md`: fragment ids, transclusion
  parsing, styling, indexing, expansion, and link creation
- fragment ids: `id` on paragraphs, lists, list items, and code blocks; org reads
  `#+ATTR_SQUID: :id` above the element; markdown reads `<!-- id: … -->` inside a paragraph,
  inside a list item's own text (for the whole item), or on an id line above a block, and
  warns when an id line attaches to nothing
- the markdown inline parser recognizes only squid's id and transclude comments; other
  html comments stay text
- transclusion: org `#+TRANSCLUDE:` is its own syntax node; a markdown paragraph of one link
  plus `<!-- transclude … -->` becomes `Block.transclusion`; both formats share one option
  parser and warn on unsupported options; org-transclusion's other options are skipped
- breaking: `QuotedReference` is now `Transclusion`, `EditorModel.quotedReferences` is
  `transclusions`, and `TransclusionDisplayMode` and `TransclusionSelection` moved to
  `SquidCore`
- style: `.transclusion(kind)` selector and `BlockStyle.transclusionDisplay` (default
  `.full`); `Theme.resolve` takes the target kind from the caller, by default the kind the
  link syntax spells
- index: fragment ids join the shared namespace; transclusions are indexed with
  `kind: .transclusion`
- workspace: `expand` re-parses the selected source slice in the target's format, with
  status, nested expansions, cycle and depth handling, and grapheme-counted excerpts;
  `createLink` inserts heading and block ids as needed; `LinkDestination.listItem` exists
  because a one-item list shares its item's span; anchored links now follow moves across
  roots by converting to the matched element's id
- parsers gained non-throwing `syntaxTree(_:)` so expansion has no unreachable error path
- rationale: completes the engine track's reference features before the editor track
- version bump: 0.8.0 to 0.9.0 (minor - new api and breaking renames, allowed in a minor
  release before 1.0)

### 2026-12-03 (v0.8.0, 15:20 CET, phase c index and link resolution)

- implemented phase c of `Docs/implementation_plan.md`: an incrementally updated index that
  resolves every link form, plus id-insertion edits and move plans
- decided with the maintainer: a new `SquidWorkspace` target (parsers, normalizer, index)
  owns parsing files and all format-specific edits, so `SquidIndex` stays format-free; the
  `Normalizer` parses link syntax into `LinkAddress` and `Anchor`, which moved to
  `SquidCore` together with `Link.destinationSpan` and the interim `SourceEdit`
- normalization now also sets `Heading.customID` and the `#+NAME:` label of paragraphs,
  lists, and code blocks, so org anchors resolve
- breaking: `SquidIndex` rewritten around `FileKey`; `LinkTarget` gained section, anchor,
  and fragment cases and lost `path`; `unresolved` carries only a reason, with new
  `invalidURL`; `ReferenceTarget` deleted; `HeadingID` and `FragmentID` moved to
  `SquidIndex`; `DocumentLink` and `DocumentSummary` reshaped
- the index keeps links by source, by target file, and by the name they depend on, so an
  update re-resolves exactly the affected links; a seeded property test runs 200 random
  update and removal sequences against full rebuilds
- wrote the github slug rule into the design (`HeadingSlug`), closing that known issue
- move plans collect conversions' id insertions once per file instead of per link, so two
  conversions never insert the same id twice; anchored links can't follow a move across
  roots until phase d can insert heading ids
- dropped the planned `WorkspaceRoot` location: roots are names, and the caller maps keys
  to files
- version bump: 0.7.0 to 0.8.0 (minor - new targets and api, and breaking index changes,
  allowed in a minor release before 1.0)

### 2026-12-03 (v0.7.0, 13:10 CET, phase b metadata and identity parsing)

- implemented phase b of `Docs/implementation_plan.md`: both parsers read every metadata
  and identity carrier byte-exactly, and `Normalizer` fills `Document.metadata`,
  `Document.id`, and `Heading.id`
- org: `#+KEY: value` lines are `.keyword` nodes; affiliated keywords are flagged when
  directly above a paragraph, list, or source block; a file-level property drawer is
  recognized only as the first non-blank lines; headings own their planning line and
  property drawer, so `OrgHeading.fullSpan` now covers them
- markdown: `.frontMatter` reads a flat yaml subset with a hand-written parser (plain and
  quoted scalars; everything else is `nil` or an unrecognized line); atx headings take a
  trailing `<!-- id: … -->` out of the title into `MarkdownHeading.idComment`
- ids are validated by the package-level `StableIdentifier`; unusable, non-scalar, or
  repeated ids are errors, and unread front matter produces notes
- metadata keys are lowercased and a later entry wins; keyword lines, drawers, front
  matter, and planning lines never become blocks, so documents that used to show them as
  raw blocks no longer do
- moved the trimmed-rest helper into `SourceScanner` so both parsers share it
- setext headings aren't parsed yet, so their id comment waits; the manual github anchor
  check stays open
- rationale: phase c's index needs stable document and heading ids, and named blocks
- version bump: 0.6.0 to 0.7.0 (minor - new public api and new syntax node cases, which
  break exhaustive switches; allowed in a minor release before 1.0)

### 2026-12-03 (v0.6.0, 12:05 CET, phase a style resolution)

- implemented phase a of `Docs/implementation_plan.md`: `Theme.resolve(_:)` resolves a
  complete text and block style for every block and inline of a `Document`
- added `TextStyleOverrides` and `BlockStyleOverrides` (all properties optional) for rules;
  `TextStyle` and `BlockStyle` are now the complete resolved values, and
  `TextStyle.builtInDefault` is where resolution starts
- breaking: `StyleRule` takes overrides instead of optional complete styles, and
  `TextStyle` lost its paragraph spacing, which `BlockStyle` margins already cover
- `Theme` merges same-selector rules once at construction, so resolution is a single
  pass with one dictionary lookup per element
- `StyledDocument`, `StyledBlock`, and `StyledInline` mirror the document node for node and
  hold styles only, so no content is copied; list items are children of their list
- the style test target now depends on the parsers and normalizer, so a test resolves
  real org and markdown input
- rationale: typography is the core concern, and milestone 4 needs resolved styles
- version bump: 0.5.0 to 0.6.0 (minor - new public api, and breaking changes to style
  types, which semantic versioning allows in a minor release before 1.0)

### 2026-12-03 (v0.5.0, 11:24 CET, implementation plan)

- added `Docs/implementation_plan.md` with lettered phases A to K: style resolution,
  identity parsing, index and links, fragments and transclusion, then source storage,
  sessions, presentation, text and code documents, optional lsp, live integration, and
  performance gates
- each phase lists its design section, dependencies, tasks, and tests; one definition of
  done covers coverage, lint, docs, versioning, and maintainer review
- added an interim `SourceEdit` contract so the engine track can emit edits before
  milestone 3 delivers revision-checked transactions
- linked the plan from the design doc and `AGENTS.md`
- rationale: the design says what to build; the plan gives agents an ordered, checkable
  path through it
- version remains 0.5.0: documentation only, and `v0.5.0` is not released yet

### 2026-12-03 (v0.5.0, 11:15 CET, design review fixes)

- worked in the 16 findings of the external design review in `Docs/review_results.md`
- style cascade: rules set only named properties; defaults, document, blocks, then
  inlines, innermost wins, later rule wins among equal selectors; text properties
  inherit, block properties don't
- index: files keyed by `FileKey` (root and path) apart from their optional id, so
  duplicates and missing ids don't collapse entries; links also keyed by address, so
  updates re-resolve exactly the affected links in both directions
- links keep their written address and destination span; anchors record their kind
- headless wording: squid returns edits and move plans, the caller decides; move plans
  include `id:` conversions for links a path can't follow, and show post-move results
- cross-document edits (link plus id insertion) are atomic change sets in milestone 3
- ids get a character set; present but unusable ids get an error and no edit
- text and code files get an opt-in `squid-id:` line comment, inserted only on request
- markdown markers in list items identify the whole item; first fragment release covers
  paragraphs, lists, list items, and code blocks; `#+NAME:` parsing moved into phase 5
- fixed transclusion option order and target-based cycle detection; marked the
  text/code list as an outline; milestone 3 tests logical selections, not viewports;
  updated the block and inline examples and the phase 3 span status
- rationale: the review found contradictions and gaps, several caused by today's
  headless decision invalidating user-confirmation flows
- version remains 0.5.0: documentation only, and `v0.5.0` is not released yet

### 2026-12-03 (v0.5.0, 10:36 CET, typography verification limitation)

- listed under known open issues that squid can't verify typography itself, because it
  has no frontend; its guarantee covers only the resolved style values
- rationale: the main risk of the headless decision, recorded before the design review
- version remains 0.5.0: documentation only, and `v0.5.0` is not released yet

### 2026-12-03 (v0.5.0, 10:29 CET, headless engine without frontends)

- dropped the terminal and graphical frontends; squid is a headless engine, and editors
  built on it live outside this repository
- kept the editing engine (storage, transactions, history, sessions, presentation
  mapping); removed milestone 5, and replay and property tests verify editing instead
- style resolution yields platform-neutral resolved values; dropped the
  `AttributedString` and `NSAttributedString` conversion from phase 4
- rewrote rendering direction around the presentation snapshot boundary; squid apis use
  logical source positions only
- linux and windows stay postponed; the decision is to be revisited later
- updated `AGENTS.md`, the readme, the hand-off note, and the known open issues
- rationale: frontends would force a gui toolkit choice on every platform and complicate
  multi-platform work; a headless engine avoids that choice entirely
- version remains 0.5.0: documentation only, and `v0.5.0` is not released yet

### 2026-12-03 (v0.5.0, 10:14 CET, design consistency pass before review)

- renamed the quoted inclusion feature to transclusion across the design doc, `AGENTS.md`,
  and the readme, including the markdown marker `<!-- transclude -->`; "quote" now means
  only block quotes, which removes the clash with `Block.quote` and `StyleSelector.quote`
- added `StyleSelector.transclusion` with document, section, and fragment kinds, and
  `BlockStyle.transclusionDisplay`, so themes can set the default display mode; with no
  rule or override the mode is full
- made markdown front matter required and limited it to a flat yaml subset parsed without
  a dependency; other yaml stays raw with an info diagnostic
- split the roadmap into an engine track (phases 4 to 6, first) and an editor track
  (milestones 2 to 8, after it), with milestone 7 joining them; added status lines to
  every phase and pointed phase 7 to the milestones
- defined unlinked mentions as search results that never become links
- corrected the org heading drawer position (after an optional planning line) and adopted
  github's numeric suffixes for duplicate slugs
- added a known open issues section to the design doc
- rationale: remove inconsistencies and list known gaps before handing the design to
  another agent for review
- version remains 0.5.0: documentation only, and `v0.5.0` is not released yet

### 2026-12-03 (v0.5.0, 10:06 CET, postpone linux and windows)

- postponed linux and windows; macos is the only target platform for now
- milestone 1 (linux compatibility) is postponed and delivery starts with milestone 2;
  the terminal proof in milestone 5 targets macos only
- postponed the transport evaluation; the engine runs in-process, while session contracts
  stay asynchronous, versioned, and serializable so a transport can be added later
- engine targets keep using only the swift standard library and foundation, with appkit,
  textkit, and core text confined to frontend and rendering adapters
- added a platform scope section to the design doc, a dated note to the editor hand-off,
  and updated `AGENTS.md` and the readme; the linux, windows, and transport findings stay
  in the docs for when the work resumes
- rationale: the maintainer doubts the typography requirements can be met easily on other
  platforms' text stacks, so they must be proven on macos first; keeping the engine free
  of apple frameworks costs little and keeps portability possible
- version remains 0.5.0: documentation only, and `v0.5.0` is not released yet

### 2026-12-03 (v0.5.0, 10:00 CET, org named blocks as anchors)

- org `::name` search options now match a block's `#+NAME:` keyword and resolve to
  `.anchor`, next to `::*Title` and `::#custom-id`; `#+NAME:` stays a local label, separate
  from the global fragment id, and a block can have both
- anchors without a path search the linking document (markdown `#slug`, org `[[name]]`)
- corrected the 09:17 link rules: an untyped org link is a path only when it starts with
  `/`, `./`, or `../`, matching org; `[[design.org]]` is a search in the current document
- several matches resolve to the first in document order, as in org; no fallback to org's
  plain-text search
- rationale: standard org links and org-transclusion already target named blocks, and the
  bare-path rule contradicted org's own link semantics
- version remains 0.5.0: documentation only, and `v0.5.0` is not released yet

### 2026-12-03 (v0.5.0, 09:57 CET, fragments and quotes design)

- rewrote "Referenceable Fragments and Quoted Inclusions" in the design doc; it had model
  types and placeholder syntax but no identity, syntax, or behaviour rules
- a fragment is one whole block; sub-block ranges are out because their boundaries drift
  without a reconciliation policy
- fragment ids join the document and heading namespace and are assigned on demand
- org fragment ids use the `#+ATTR_SQUID: :id` affiliated keyword, which org exporters
  ignore; org list items are not individually addressable as a result
- markdown fragment ids reuse the heading comment, inside paragraph or list item text or
  on its own line above a block; obsidian `^id` rejected because other renderers show it
- quotes use org-transclusion's `#+TRANSCLUDE:` in org for compatibility, and a link plus
  `<!-- quote -->` in markdown so other renderers still show a working link
- quotes are live and read-only, the style engine chooses the display mode unless the
  quote overrides it, and nested quotes expand to a depth limit with cycle detection
- added `QuoteSelection`, an optional `displayMode`, and `LinkKind` so backlinks mark quotes
- rationale: settled with the maintainer as the follow-up to the link design
- version remains 0.5.0: documentation only, and `v0.5.0` is not released yet

### 2026-12-03 (v0.5.0, 09:47 CET, heading identity for links)

- documents and headings share one id namespace, matching org-id and org-roam, so
  heading-level `id:` links in existing org collections resolve instead of breaking
- org heading ids live in the heading's property drawer; markdown heading ids live in an
  html comment at the end of the heading line, which renderers hide and which moves with
  the heading; `Normalizer` strips it into a new `Heading.id`
- rejected pandoc `{#…}` anchors as global ids (short local names collide across files)
  and custom-key attributes (github shows them as heading text)
- heading ids are assigned only when squid creates a link to the heading, so files don't
  get an id under every heading; document ids stay automatic
- `HeadingID` now means a stable id only; added `LinkTarget.anchor` for headings named by
  slug, title, or custom id, which break on rename by design
- rationale: closes the open question left by the 09:17 link design entry
- version remains 0.5.0: documentation only, and `v0.5.0` is not released yet

### 2026-12-03 (v0.5.0, 09:17 CET, cross-document link design)

- rewrote "Cross-Document Links" in the design doc; the section had goals and example
  types but no rules for identity, resolution, scope, or rename
- identity is a stable in-file ID (org `:ID:` property drawer, Markdown front matter `id`),
  not the path, so rename and move keep `id:` links intact; org placement matches org-id
  and org-roam
- documents without an ID get a generated UUID through an insertion edit the host applies
  without prompting; duplicate IDs warn and resolve as `ambiguousID`
- path links resolve exactly as written, relative to the linking document and only within
  its root; `id:` links cross the caller-supplied workspace roots
- merged `LinkTarget` and `ReferenceTarget` into one `LinkTarget` in `SquidIndex` with
  section, fragment, and reasoned unresolved cases; dropped the `path` case
- rename/move yields link-rewriting transactions applied after user confirmation
- the index updates per document and keeps unresolved links as the broken-link report
- rationale: settled with the maintainer so implementation can start; all of this is
  planned, and stable IDs need property drawer and front matter parsing first
- version remains 0.5.0: documentation only, and `v0.5.0` is not released yet

### 2026-12-02 (v0.5.0, 08:59 CET, post-release version bump rule)

- added a post-release step to the `AGENTS.md` release process: before every commit on
  `develop`, the agent checks whether `v<VERSION>` is already tagged and, if so, bumps
  `VERSION` in that commit using the `semantic-versioning` skill, even for documentation-
  or ci-only changes
- the first commit after a release also switches the readme installation snippet from
  the `develop` branch to the released version
- rationale: the maintainer should not have to remember the bump; without it, `VERSION`
  stays equal to the released tag and `develop` prereleases are skipped
- version remains 0.5.0: `v0.5.0` is not released yet, so no bump is due

### 2026-12-02 (v0.5.0, 08:40 CET, github actions ci and releases)

- added `.github/workflows/checks.yml`, a reusable workflow with strict swift-format lint,
  tests with the coverage gate, and a release build, called by both other workflows
- added `build.yml` for `develop` and `feature/**`, publishing a `v<VERSION>-pre.<run>`
  prerelease after each passing push to `develop`
- added `release.yml`, which validates pull requests into `main` and publishes `v<VERSION>`
  after the merge, with notes listing the commits since the previous release
- `Scripts/coverage.sh` now fails when any region or line is missed
- documented the workflows and the release process in `AGENTS.md` and `README.md`
- rationale: release through github actions like the maintainer's token-torch and
  senor-particle projects, keeping their `v` tag prefix and immutable-tag rule while
  dropping the app-specific signing, notarization, and sparkle steps; the checks live in
  one reusable workflow instead of being duplicated
- version remains 0.5.0: ci, scripts, and documentation only; 0.5.0 is not yet released

### 2026-12-02 (v0.5.0, 08:38 CET, swift-format pass)

- formatted `Sources/`, `Tests/`, and `Package.swift` with `swift format` under the
  existing `.swift-format` configuration, clearing all 486 strict lint findings
- changes are formatting only: import order, trailing commas, spacing, line breaks before
  `else`, wrapped expressions, and access modifiers moved from extensions onto their
  members
- all tests pass and coverage stays at 100% (894 regions; lines rose from 2488 to 2507
  through re-wrapping)
- rationale: CI enforces strict lint, so the code must pass it first
- version remains 0.5.0: no behavior or api changes

### 2026-12-02 (v0.5.0, 08:28 CET, readme, license, and documentation cleanup)

- added `README.md` with features, status, requirements, installation, usage, modules, and
  development commands; the usage example was compiled and run against the package
- added an MIT `LICENSE` without a year in the copyright notice, and recorded the license
  in `AGENTS.md`
- filled the `AGENTS.md` placeholders: code review before commits, project-specific
  security rules, and documentation requirements for comments, DocC api docs, the design
  doc, and the readme
- replaced the version-pinned "not implemented in v0.4.0" wording in the design doc and
  `AGENTS.md` with "not yet implemented"
- replaced the hand-off's "repository state at hand-off" section with the current state,
  since all hand-off work is committed
- rationale: prepare the public repository for readers and keep status statements from
  going stale with each version
- version remains 0.5.0: documentation and licensing only, with no code changes

### 2026-12-02 (v0.5.0, 08:16 CET, release branch)

- reserved the remote `main` branch for releases; `develop` takes all regular work
- removed the local `main` branch; `develop` is the only local branch
- rationale: keep release history separate from ongoing development
- version remains 0.5.0: workflow convention only, with no code changes

### 2026-12-02 (v0.5.0, 08:15 CET, github remote and develop branch)

- added the github remote `origin` and made `develop` the default branch; `main` also
  exists on the remote
- recorded both in the `AGENTS.md` technology stack
- rationale: the project now has a shared remote, and agents need to know which branch
  work targets
- version remains 0.5.0: repository setup only, with no code changes

### 2026-12-02 (v0.5.0, 08:09 CET, coverage script per-target test bundles)

- `Scripts/coverage.sh` now passes every `.xctest` bundle in the bin path to `llvm-cov`
  instead of one hardcoded `SquidPackageTests` bundle
- restored the script's executable bit, which the rename had dropped
- rationale: swift 6.4 builds one test bundle per test target, so the single-bundle path
  no longer existed and the coverage gate failed after the tests passed
- verified after the rename: all tests pass, 894 regions and 2488 lines at 100% coverage
- version remains 0.5.0: build script only, shipped with the unreleased rename

### 2026-12-02 (v0.5.0, 08:05 CET, rename project to squid)

- renamed the package and library product from `RedBook` to `Squid`, and every source
  and test target from `RedBook*` to `Squid*` (for example `SquidCore`, `SquidOrgTests`),
  including their directories under `Sources/` and `Tests/`
- renamed `Docs/redbook_software_design.md` to `Docs/squid_software_design.md` and updated
  references in `AGENTS.md`, the docs, `Scripts/coverage.sh`, and all imports; planned
  module names follow (`SquidLSP`, `SquidText`, `SquidPresentation`)
- earlier log entries keep the old names as history; the repository folder name is unchanged
- rationale: the maintainer disliked "red book"; "Squid" keeps a casual maritime theme and
  squid make ink, which fits a writing engine
- version bump: 0.4.0 to 0.5.0 (MINOR - breaking rename of every module; pre-1.0, so the
  breaking change bumps MINOR rather than declaring 1.0.0)

### 2026-12-02 (v0.4.0, 07:14 CET, skill location references)

- pointed `AGENTS.md` at `.claude/commands/init-session.md` and `.claude/skills/` instead
  of the removed `.codex/skills/` and `.agents/skills/` directories
- rationale: the duplicate codex and agents skill copies were deleted, so the old paths
  sent agents to files that no longer exist
- version remains 0.4.0: documentation only, with no code changes

### 2026-12-02 (v0.4.0, 07:13 CET, repository ignore and attribute files)

- added a project-specific `.gitignore` covering `.DS_Store`, `.build/`, `.swiftpm/`,
  `xcuserdata/`, `DerivedData/`, and `.claude/settings.local.json`
- removed the generic cross-language `.gitattributes`
- rationale: the previous template `.gitignore` was deleted and listed tooling this swiftpm
  package does not use; the new file stays self-contained instead of relying on a personal
  global ignore, and the attributes file mostly covered languages and formats absent here
- version remains 0.4.0: repository configuration only, with no code changes

### 2026-10-14 (v0.4.0, 18:17 CEST, editor foundation hand-off)

- recorded editor gaps, platform findings, swiftnio windows limitations, ipc alternatives,
  framed tcp/protobuf, shared memory, and the emacs comparison in
  `Docs/editor_foundation_handoff.md`
- linked the hand-off from `AGENTS.md` and captured pending windows plan integration,
  research sources, validation limits, open decisions, and concrete continuation steps
- rationale: resume implementation and transport evaluation without repeating research
  or treating proposals and dated dependency findings as implemented support
- version remains 0.4.0: documentation only, with no code or dependency changes

### 2026-10-14 (v0.4.0, 17:56 CEST, remote-capable sessions and transport evaluation)

- added future cross-machine communication and end-to-end performance requirements to
  the shared editor implementation plan and `AGENTS.md`
- planned a versioned asynchronous service boundary with revisioned transactions,
  acknowledgements, incremental updates, reconnect, and snapshot resynchronization
- retained grpc as a candidate alongside framed binary tcp and zenoh shared-memory
  optimization; no transport runtime has been selected or added
- rationale: preserve remote operation while choosing local optimizations from editor
  workload measurements rather than assuming one rpc framework provides the best performance
- clarified backend workspace ownership, durable recovery boundaries, and separate local
  frame-budget versus remote-acknowledgement metrics
- version remains 0.4.0: architecture planning only, with no engine or dependency changes

### 2026-10-14 (v0.4.0, 17:26 CEST, shared editor implementation plan)

- integrated a staged terminal/graphical editor implementation plan into the design document
- proposed retaining swift with native linux validation first, followed by indexed source
  storage, transactions/history, view state, mapped presentation, and separate frontend proofs
- planned optional lsp, index/reference services, host contracts, and performance/coverage gates
- rationale: share editing semantics while isolating terminal cells, graphical layout, and
  platform input; linux support alone does not require rewriting the existing engine
- compared swift, rust, c++, and c and documented static linux sdk packaging constraints
- synchronized `AGENTS.md` with the planned frontend boundaries and unverified linux target
- version remains 0.4.0: implementation planning only; no engine, platform, or dependency changes

### 2026-10-14 (v0.4.0, 17:01 CEST, general text and lsp code architecture)

- extended `Docs/redbook_software_design.md` with shared source documents, verbatim
  text and whole-file code projections, and source-range analysis annotations
- planned an optional `RedBookLSP` module for caller-configured language servers,
  capability negotiation, synchronization, symbols, semantic tokens, and diagnostics
- documented source-coordinate conversion, revision-aware analysis, and the boundary
  between temporary symbol ranges and durable fragment identity
- rationale: support additional text formats and external code analysis while preserving
  source fidelity, existing parser boundaries, and user-controlled typography
- synchronized `AGENTS.md` guidance and documented extension acceptance scenarios;
  these are design targets, not implemented engine capabilities
- version remains 0.4.0: architecture documentation only, with no code or dependency changes

### 2026-10-14 (v0.4.0, repository skills for codex)

- added the init-session skill under `.codex/skills/` and git-workflow,
  recent-updates, and semantic-versioning skills under `.agents/skills/`
- refreshed `.slopctl/tracker.yml` to track the installed skills
- rationale: make the existing project workflow conventions available to codex
- version remains 0.4.0: this change adds workflow documentation and metadata
  without changing application code or public API

### 2026-08-28 (v0.4.0, nested/multi-line list parsing for org and Markdown)

- implemented list parsing in both `OrgBlockParser` and `MarkdownBlockParser` — unordered
  (org `-`/`+`/indented `*`; Markdown `-`/`+`/`*`) and ordered (`\d+[.)]`, both formats) —
  closing the last Phase 2 gap called out in `AGENTS.md`'s "not yet implemented" list. Lists
  were previously routed one line at a time to the lossless `.unknown`/`RawBlock` fallback;
  `Block.list(ListBlock)`/`ListBlock`/`ListItem` already existed in `RedBookCore` unproduced,
  so this was again a parser gap, not a model gap for the container types
- user chose the full scope on all three open design questions rather than the minimal
  default: nested sublists (not flat-only), multi-line item content via continuation lines
  (not single-line-only), and capturing each ordered list's real start number in the
  semantic model (not dropping it) — making this the largest single feature added to the
  parsers so far, a genuine recursive-descent, indentation-sensitive block consumer shared
  in shape (though not in code) by both formats
- `Sources/RedBookCore/ListKind.swift`: `case ordered` gained an associated `start: Int`
  (breaking any bare `.ordered` reference — the only one was
  `Tests/RedBookCoreTests/BlockTests.swift`); `.unordered` stays bare
  (`Sources/RedBookCore/ListKind.swift`)
- design validated with the same adversarial review pattern used for the v0.3.0 emphasis
  recursion before writing any code; the review caught three real bugs in the draft before
  implementation: (1) a genuine data-corruption bug where stripping each continuation
  line's leading indentation before joining and re-parsing would have silently misaligned
  every inline span (link/emphasis/code) past a wrapped list item's first physical line —
  the fix is that item paragraph text is built the same raw, unstripped way
  `consumeParagraph` already joins wrapped lines; (2) a reachable infinite-loop gap where a
  non-marker line at exactly an item's own indent matched neither of two enumerated
  catch-all sub-conditions — fixed by making the catch-all unconditional; (3) a
  list-fragmentation bug where two consecutive blank lines between siblings would have
  split one loose list into two, since blank-line lookahead only peeked one line past a
  single blank rather than the whole run — fixed by looking past the entire blank run and
  deciding absorb-or-not atomically, consuming all of it in one shot on a match (reusing the
  existing single-blank-run consumer via a checkpoint/rollback pattern) or none of it
- found and fixed a second unreachable-dead-code trap during implementation, same shape as
  the emphasis session's `OrgEmphasisMarker` "already open" guard: a `ListMarkerMatch` shape
  with `family: Family` and a sibling `number: Int?` field left a `firstMarker.number ?? 1`
  fallback in `parseList` that could never execute (an ordered family always carries a real
  number by construction). Fixed by moving the number onto `Family.ordered`'s own associated
  value instead of a separate optional field, making "ordered but no number" unrepresentable
  rather than defended against — then had to add a dedicated `sameListFamily` helper, since
  `Family`'s now-correct `Equatable` synthesis would otherwise treat two ordered items with
  different written numbers (e.g. "5." then "6.") as different list families and wrongly end
  the list after one item
- Markdown needed one structural addition beyond org's shape: two list-marker entry points,
  not one — an uncapped `rawListMarker` for classifying a line already known to be inside a
  list item (nested markers sit well past any top-level threshold), and a
  `<= 3`-leading-space-capped `topLevelListMarker` (mirroring `fencedCodeBlockOpening`'s own
  cap) for deciding whether a fresh top-level list starts. Reusing the capped version inside
  the recursive item consumer would have silently capped nesting depth and misrouted deep
  continuation text into Markdown's unrelated `>= 4`-spaces-means-indented-code rule; org has
  no such cap at either level, matching its own convention of allowing indented top-level
  lists
- `isOutOfScopeBlockStarter`'s list-marker-recognizing switch arms are removed from both
  parsers (org's `-`/`+`/indented-`*` arms and the ordered `default` arm; Markdown's
  list-detecting half of `-`/`*`/`+`, keeping `isBreakOrUnderlineLine` for thematic
  breaks/setext underlines) — list detection now runs earlier in the dispatch chain in both
  `parse()` and `consumeParagraph()`'s stop-condition, making those arms unreachable; left in
  place they would have been exactly the kind of dead code `AGENTS.md`'s coverage-gate
  guidance warns against
- added two new block-level round-trip property suites (`OrgListRoundTripTests`,
  `MarkdownListRoundTripTests`) with a validated fixture set covering every classification
  branch directly (siblings, nesting, family changes at both the sibling and nested level,
  loose lists, multi-blank-line runs, over-indented nesting, the Markdown indentation-cap
  boundary, and a 3-level-deep nesting fixture proving the raw/capped detector split) —
  these are what catch a lost or duplicated character in the new consumers' span
  bookkeeping, the same role the v0.3.0 inline round-trip suites play for inline parsing
- verified: `swift test` (396 tests, up from 346) and `Scripts/coverage.sh` both green,
  100% line and region coverage held across all `Sources/` targets (894 regions, 2488
  lines, up from 750/2011)
- bump `VERSION` 0.3.0 to 0.4.0 (MINOR): new parser behavior plus new public API surface
  (`ListKind.ordered(start:)`, new `OrgList`/`OrgListItem`/`OrgListKind`/`MarkdownList`/
  `MarkdownListItem`/`MarkdownListKind` type families) with no removal of existing public
  API, matching the semantic-versioning skill's MINOR criteria and the project's own v0.3.0
  precedent for treating an enum-case-shape change as MINOR rather than MAJOR at 0.x

### 2026-08-28 (v0.3.0, emphasis/strong/inline-code parsing for org and Markdown)

- implemented emphasis, strong emphasis, and inline code spans in both `OrgInlineParser`
  and `MarkdownInlineParser` — org: `*bold*`, `/italic/`, `_underline_`, `+strikethrough+`,
  `~code~`, `=verbatim=`; Markdown: `*em*`, `_em_`, `**strong**`, `__strong__`, `` `code` ``
  — closing the gap called out in `MarkdownInlineParser`'s former doc comment and in
  `AGENTS.md`'s "not yet implemented" list. `Inline.emphasis`/`.strong`/`.code` already
  existed in `RedBookCore` unproduced; this was a parser + normalizer gap, not a model gap
- fixed a real bug along the way: a Markdown backtick code span such as `` `see [a](b)` ``
  previously had its bracket syntax parsed as a real link; the inline dispatch loop now
  tries a code span first, so it binds tighter than a link
- added `Inline.underline`/`.strikethrough` to `RedBookCore` (beyond the design doc's
  listed enum) for org's `_underline_`/`+strikethrough+`, and `StyleSelector.emphasis`/
  `.strong`/`.underline`/`.strikethrough` to `RedBookStyle` alongside the existing
  `.inlineCode`, so a theme — not a parser — decides whether emphasis renders italic
- both parsers were rewritten around a recursive `parseInlines(within:)` that tracks a
  stack of open delimiters, so emphasis nests and can contain links/other markers; org's
  `~`/`=` and Markdown's code spans stay non-recursive and byte-exact, matching org's own
  rule that verbatim content is never re-parsed (e.g. `~[[a][b]]~` never parses a link)
- Markdown emphasis matching is explicitly simplified, not CommonMark-spec-complete: no
  full left/right-flanking delimiter-run algorithm or rule-of-three constraint, `_`
  rejected intraword, a run of 3 opens as strong (length 2) leaving the remainder for the
  next iteration (so `***x***` nests strong containing emphasis without special-casing),
  and a link is never allowed to nest inside its own label (an `allowsLink` flag threaded
  through the parser — org needs no such flag, since its label-boundary scan already
  excludes raw `[`)
- two design points worth remembering for future parser work: the closer test always runs
  before dispatch (every marker recognized here is also its own closer, so dispatching
  first would make a nested call consume its parent's closer as a fresh opener), and no
  "already open" guard is needed on top of that closer test — by the time dispatch reaches
  a marker, the closer test already guarantees it isn't open, so such a guard would be
  unreachable dead code under the coverage gate (found and removed during implementation,
  once for org's `OrgEmphasisMarker` and once for Markdown's `MarkdownEmphasisMarker`)
- added two new inline round-trip property test suites (`OrgInlineRoundTripTests`,
  `MarkdownInlineRoundTripTests`) asserting every top-level inline node's span, sliced
  directly from the source, tiles the region exactly — the existing block-level round-trip
  suites concatenate block `fullSpan`s and so cannot see inline structure at all; this was
  the only coverage that would have caught a lost or duplicated character in the new
  parsers' flush bookkeeping
- verified: `swift test` (346 tests, up from 292) and `Scripts/coverage.sh` both green,
  100% line and region coverage held across all `Sources/` targets (750 regions, 2011
  lines, up from 573/1578)
- bump `VERSION` 0.2.1 to 0.3.0 (MINOR): new parser behavior plus new public API surface
  (`Inline.underline`/`.strikethrough`, `StyleSelector` additions, new `OrgEmphasis`/
  `OrgLiteral`/`MarkdownEmphasis`/`MarkdownCodeSpan` types and their marker enums) with no
  removal or behavior change to existing public API, matching the semantic-versioning
  skill's MINOR criteria

### 2026-08-28 (v0.2.1, full swift-coding-conventions + swift-testing-pro retrofit of Tests/)

- bump `VERSION` 0.2.0 to 0.2.1 (PATCH): this retrofit and the preceding `Sources/` retrofit are
  both pure internal refactoring — same types, same signatures, same behavior (all 292 tests
  pass unchanged) — with no public API change, matching the semantic-versioning skill's PATCH
  criteria. Neither retrofit had bumped the version at the time; correcting that gap here

- applied the same full retrofit given to `Sources/` to `Tests/`, at explicit user request,
  plus swift-testing-specific conventions from the `swift-testing-pro` skill (loaded for this
  pass since it directly bears on `#expect`/`#require` usage)
- split every multi-type test file into one file per `@Suite` — `Tests/` went from 23 files to
  28 (`SourceLineTests`→`SourceLineTests`+`LineReaderTests`; `DocumentIndexTests`→
  `DocumentIndexTests`+`DocumentLinkTests`; `StyleTests`→`TextStyleTests`+`BlockStyleTests`+
  `StyleRuleTests`; `ReferencesTests`→`ReferenceTargetTests`+`QuotedReferenceTests`)
- removed the redundant `@Suite` attribute from every test struct — per swift-testing-pro,
  any type containing `@Test` methods is automatically a suite; `@Suite` is only needed to name
  one or attach traits, neither of which applied here
- replaced every force-unwrap (`URL(string:)!`, `link.labelSpan!`) and every `try!`
  (`try! OrgParser().parse(...)`, `try! MarkdownParser().parse(...)`) with `try #require(...)`
  / a `throws` helper plus plain `try`, marking the affected `@Test` functions `throws` —
  the swift-testing-idiomatic replacement, not a manual guard, per swift-testing-pro's guidance
  that `#require` is "cleaner than force-unwrapping in tests" and stops the test immediately on
  a failed precondition rather than producing confusing secondary failures
- fixed every bare-boolean `#expect(x)` to `#expect(x == true)`; swift-testing-pro additionally
  confirms negated booleans (`#expect(!x)`) are not just a style violation but "defeats Swift
  Testing's macro expansion," producing worse failure messages — a genuine correctness note
  beyond the style rule
- self./Self. qualification and explicit returns applied to private test helper methods
  (e.g. `private func parse(...)` called as `self.parse(...)` throughout)
- verified after each module: `swift test` (292 tests, same count as before — this pass changed
  no test behavior, only style) and `Scripts/coverage.sh` green throughout, 100% line and region
  coverage held; a final paren-balanced Python check (grep's naive regex produces false
  positives on nested `#expect(...)` calls) confirmed zero remaining bare-boolean `#expect`
  calls package-wide
- rationale: completes the swift-coding-conventions retrofit started in the previous entry;
  `Tests/` was explicitly deferred there pending this scope decision

### 2026-08-28 (v0.2.0, restore AGENTS.md and UPDATES.md after skill-install reset)

- installing the `swift-coding-conventions` skill triggered a broader re-init/merge that reset
  AGENTS.md's marker-bounded sections (Mission Statement, Technology Stack, Development
  Guidelines, Testing, "Last updated") back to the generic template placeholders, and reset
  UPDATES.md to only its original 2025-10-05 entry, silently dropping all nine Phase 2 log
  entries below — despite this file's own header stating content below the marker is never
  overwritten by slopctl init/merge
- restored both files: AGENTS.md's Phase 2 content re-added to the same marker sections,
  keeping the new "Swift Coding Standards" section (referencing `swift-coding-conventions` and
  `swift-build-commands`) exactly as the skill install added it; this log's Phase 2 entries
  re-added below, newest-first, in their original order
- rationale: an append-only log losing entries is a correctness bug regardless of cause; since
  the user asked to restore "the Phase 2 documentation," and UPDATES.md is that documentation
  in the most literal sense, restoring it was treated as in scope alongside AGENTS.md

### 2026-08-28 (v0.2.0, full swift-coding-conventions retrofit of Sources/)

- installed the `swift-coding-conventions` skill (user-initiated) and applied it to every file
  in `Sources/` at the user's explicit request for a full retrofit rather than go-forward-only
  or a partial pass
- split every multi-type file into one file per top-level type — `Sources/` went from 33 files
  to 58 (e.g. `Block.swift`'s enum and its nine payload structs, `Inline.swift`'s four types,
  `OrgNode.swift`'s six types, `MarkdownNode.swift`'s six types); extension-only files
  (`String+SourceText.swift`, `Normalizer+Org.swift`, `Normalizer+Markdown.swift`) were left
  alone since they introduce no new top-level type and already matched the allowed
  `TypeName+Feature.swift` pattern
- renamed `OrgSyntax.swift` to `OrgSyntaxTree.swift` and `MarkdownSyntax.swift` to
  `MarkdownSyntaxTree.swift` so filename matches type name
- applied explicit `self.`/`Self.` qualification, explicit `return` (including single-expression
  computed properties), explicit `-> Void` on Void-returning functions, and `== true`/`== false`/
  `== nil`/`!= nil` in place of bare boolean conditions and `!` negation, throughout
- eliminated all 6 force-unwraps (`reader.peek()!`, `fencedCodeBlockOpening(beginLine)!`,
  `lines.first!`/`.last!`, `bodyLines.first!`/`.last!`) by restructuring block-parser dispatch
  to pass the already-peeked line (and, for fenced code blocks, the already-computed
  fence character/length) through as parameters instead of re-deriving and force-unwrapping
  them inside the callee; the `bodyLines.first!`/`.last!` pair inside a ternary became an
  `if let`/`else` binding
- two provably-unreachable branches (found via 100% coverage tooling during Phase 2, not this
  pass) stayed simplified rather than reverted, since they remain correct under the new style
- verified after each module (Core, Org, Markdown, Normalize, Style/Index/References/Editor):
  `swift build`, `swift test` (292 tests), and `Scripts/coverage.sh` all green throughout, no
  regressions, coverage held at 100% line and region
- `Tests/` was explicitly left out of this pass — same violations exist there, plus some test
  files bundle multiple `@Suite` structs; deferred pending a scope decision
- rationale: the user installed a project-wide Swift style skill and asked for a full retrofit
  given the scale (~25 bare-boolean instances, 5 genuine force-unwrap violations, 15 files
  bundling multiple top-level types) rather than applying it only to new code

### 2026-08-28 (v0.2.0, phase 2 complete: housekeeping)

- bump `VERSION` 0.1.0 to 0.2.0 (MINOR): Phase 2 added substantial new public API surface
  across `RedBookCore`, `RedBookOrg`, `RedBookMarkdown`, and `RedBookNormalize` — real parsers,
  a `NormalizationResult` type, additive `Heading`/`CodeBlock`/`Link` fields — while every
  existing call site kept compiling unchanged, matching the semantic-versioning skill's MINOR
  criteria (new functionality, backward compatible)
- update AGENTS.md: Technology Stack now records the version manifest location, the git repo
  init date, and the full swift-testing test-target list (all 8 now exist); Development
  Guidelines records the actual implemented parser scope (headings/paragraphs/links/code
  blocks, with an explicit table-driven fallback for everything else) instead of the broader
  aspirational phase list from the design doc, plus the `package`-access scanning convention,
  the seed-don't-offset span discipline, and the `text.contains("\r")` pitfall found in step 6;
  Testing records the coverage numbers achieved and requires new source targets to land their
  test target in the same change
- rationale: closing out the approved Phase 2 (minimal parsers) implementation plan — this is
  the last step; AGENTS.md now describes the real, current state of the parsing pipeline
  rather than the pre-Phase-2 template scaffolding

### 2026-08-28 (v0.1.0, phase 2 step 7: close pre-existing coverage gap)

- add `RedBookStyleTests`, `RedBookIndexTests`, `RedBookReferencesTests`, `RedBookEditorTests`,
  covering every initializer, default, and enum case in `RedBookStyle`, `RedBookIndex`,
  `RedBookReferences`, and `RedBookEditor` — these four modules had no test target at all before
  this phase and were silently at 0%, not just under-covered
- rationale: step 7 of the approved Phase 2 plan; the 100% coverage goal set at the start of
  the phase applies to the whole package, not just the modules Phase 2 touches, so the
  pre-existing gap (visible in the very first coverage run of this phase, at 26.67%
  region / 22.86% line) had to close before the phase could be called done
- **every one of the 8 modules is now at 100% line and region coverage** — 33 source files,
  574 regions, 1417 lines, 292 tests, zero gaps

### 2026-08-28 (v0.1.0, phase 2 step 6: normalizer)

- rewrite `Normalizer.normalize(org:)`/`(markdown:)` to actually map `OrgNode`/`MarkdownNode`
  trees into `Document`/`Block`/`Inline` instead of unconditionally returning an empty
  `Document()` — the parse -> syntax tree -> normalize -> `Document` pipeline is now real
  end-to-end for both source formats
- both methods now return a new `NormalizationResult { document, diagnostics }` instead of a
  bare `Document`; nothing called the old signature yet, so this was a free change
- normalization is total: `.unknown`/out-of-scope lines become `Block.raw` with no diagnostic
  (one note per unsupported construct would be deafening on a real file); an unterminated
  `#+BEGIN_SRC`/fenced-code block still produces a `CodeBlock` plus a warning diagnostic;
  `.blank` trivia is dropped; `Document.metadata` stays empty (no metadata keywords in scope)
- link normalization contracts: an empty label is left empty rather than synthesizing
  `[.text(destination)]` (a presentation fallback belongs to the style layer, not the parser);
  `Link.destination` resolves to a `URL` only when `URL(string:)` yields a non-nil `scheme`,
  otherwise `rawDestination` carries the raw text and `destination` stays `nil`
- add `String.strippingLeadingSpaces`-based CRLF/CR normalization to `\n` for both prose and
  code text in the semantic model (the syntax tree stays byte-exact; only `Document` normalizes)
- **bug found via the coverage-driven CRLF test**: `text.contains("\r")` silently returns false
  when the CR only appears merged into a `"\r\n"` grapheme cluster (same Character-vs-byte
  distinction verified in step 0), so the fast-path guard skipped line-ending normalization
  entirely on real CRLF input; fixed by checking `text.utf8.contains(0x0D)` instead
  — a genuine parser-adjacent bug that only surfaced once real content flowed all the way
  through to `Document`, which is exactly why an end-to-end vertical slice was chosen for
  this phase over separating the syntax-tree and normalization work
- add `RedBookNormalizeTests`, including a `CrossFormatEquivalenceTests` suite asserting that
  equivalent org and Markdown fixtures normalize to equal `Document`s once spans are stripped
  — the architecture's thesis statement, not just another test
- package now at 1359 lines / 562 regions, 258 tests, still 100% line and region coverage
- rationale: step 6 of the approved Phase 2 plan and the payoff step — a real document can now
  be produced from either source format; only the pre-existing coverage gap in
  RedBookStyle/RedBookIndex/RedBookReferences/RedBookEditor (step 7) and housekeeping
  (step 8) remain

### 2026-08-28 (v0.1.0, phase 2 steps 4-5: markdown block and inline parser)

- add `MarkdownNode` and its payload types (`MarkdownHeading`, `MarkdownParagraph`,
  `MarkdownFencedCodeBlock`, `MarkdownBlankLines`, `MarkdownUnknownLines`) plus
  `MarkdownInline`/`MarkdownText`/`MarkdownLink`, mirroring `OrgNode`'s shape without sharing a
  base type with it (the two formats diverge too much for that to stay clean as scope grows)
- add `MarkdownBlockParser` (ATX headings, paragraphs, backtick/tilde fenced code, blank-line
  trivia, out-of-scope constructs — lists, block quotes, thematic breaks, setext underlines,
  4+-space indented code, HTML blocks — kept verbatim as `.unknown`) and `MarkdownInlineParser`
  (`[label](dest "title")` links, with an `!`-lookbehind guard so `![alt](src)` image markers
  are left as text, and bracket-depth counting for nested labels)
- lifted the "strip N leading spaces per physical line" mechanism (used by both org
  `#+BEGIN_SRC` and Markdown fenced-code de-indentation) into `String.strippingLeadingSpaces`
  on `RedBookCore`, and had `OrgSourceBlock.strippedBody` adopt it too — real duplication
  removed, not just paralleled
- two bugs caught by the coverage-driven test suite before landing: the ATX heading parser
  validated its separating space but never advanced past it (titles came out with a leading
  space); `MarkdownFencedCodeBlock.openingFenceSpan` was scoped to just the fence characters,
  inconsistent with org's `beginSpan` (whole line) and wrong for the unterminated-block-with-
  no-body fallback — widened to match
- `MarkdownSyntaxTree` gains `nodes`, `text(of:)`, `reconstructedSource`, matching `OrgSyntaxTree`
- add `RedBookMarkdownTests`; package now at 1192 lines / 506 regions, 225 tests, still 100%
  line and region coverage
- rationale: steps 4-5 of the approved Phase 2 plan — both source formats now parse into
  structured, source-preserving, round-trippable trees; only normalization into the shared
  `Document` (step 6) and the pre-existing coverage gap in the four untested modules (step 7)
  remain before phase close-out

### 2026-08-28 (v0.1.0, phase 2 step 3: org inline link parser)

- add `OrgInlineParser`, parsing `[[target]]` / `[[target][label]]` links out of heading titles
  and paragraph text; everything else stays as `.text` runs
- an unescaped `[` inside a target/label aborts that link attempt rather than being absorbed
  into it (otherwise a string like `[[unterminated then [[real]]` parsed as one link with a
  nonsensical target instead of correctly falling back and finding the second link) — found via
  writing the "retry after a failed link" test, not by inspection
- a link's target/label may itself contain an embedded line break, since a paragraph's raw text
  can span multiple physical lines
- wired into `OrgBlockParser`'s heading and paragraph construction, replacing the single-text
  placeholder from step 2
- package still at 100% line and region coverage (now 701 lines / 284 regions, 144 tests)
- rationale: step 3 of the approved Phase 2 plan — org headings/paragraphs now carry real
  structure instead of opaque text blobs, completing the org side of the parsing pipeline
  short of normalization (step 6)

### 2026-08-28 (v0.1.0, phase 2 step 2: org block parser)

- add `OrgNode` and its payload types (`OrgHeading`, `OrgParagraph`, `OrgSourceBlock`,
  `OrgBlankLines`, `OrgUnknownLines`) plus `OrgInline`/`OrgText`/`OrgLink` to RedBookOrg
- add `OrgBlockParser`, splitting org source into headings, paragraphs, `#+BEGIN_SRC` blocks,
  blank-line trivia, and out-of-scope constructs (lists, tables, drawers, other `#+KEYWORD:`
  lines, comments) kept verbatim as `.unknown` rather than misread as paragraph text; wired
  into `OrgParser` with a new `OrgParserConfiguration` for TODO-keyword customization
  (default `TODO`/`DONE`)
- `OrgSyntaxTree` gains `nodes: [OrgNode]`, `text(of:)`, and `reconstructedSource` (a round-trip
  check: it equals the original source for any well-formed parse)
- headings/paragraphs produce a single verbatim `.text` inline for now; real inline parsing
  (org `[[target][label]]` links) is step 3
- add `RedBookOrgTests`; package now at 610 lines / 252 regions, still 100% coverage
- rationale: this is step 2 of the approved Phase 2 plan, the first step that actually parses
  org source into structured, source-preserving nodes rather than echoing raw text back;
  two branches identified as genuinely unreachable during coverage work were simplified away
  (a `text.isEmpty` paragraph guard and a `dropFirst/dropLast` emptiness guard) rather than
  covered with contrived tests, per the coverage caveats already on record

### 2026-08-28 (v0.1.0, phase 2 step 1: additive Core model fields)

- add `Heading.todoKeyword`/`.tags`, `CodeBlock.info`, and `Link.title` to RedBookCore, all
  defaulted so every existing call site keeps compiling unchanged
- rationale: org headings and `#+BEGIN_SRC` blocks, and Markdown link titles, need these
  fields to normalize losslessly; `todoKeyword`/`.tags` also finally give `RedBookStyle`'s
  pre-existing `StyleSelector.orgTodoKeyword`/`.orgPropertyDrawer` cases something to select on
- RedBookCore now at 100% line and region test coverage (was 26.67%/22.86% at phase start)

### 2026-08-28 (v0.1.0, phase 2 step 0: scanner primitives and coverage gate)

- add `SourceScanner`, `SourceLine`/`LineReader`, and `String.substring(in:)` to RedBookCore,
  the shared cursor/line-splitting primitives the org and Markdown block parsers will build on
- adopt swift-testing (`@Test`/`#expect`) for new test suites; the two existing XCTest cases in
  `DocumentTests.swift` are left untouched, both frameworks coexist with no added dependency
- add `Scripts/coverage.sh` and record a 100% line+region coverage goal in AGENTS.md, verified
  as achievable for the new files (currently at 100%; package baseline was 26.67% region)
- rationale: this is step 0 of the approved Phase 2 (minimal parsers) implementation plan —
  the parsing layer was previously a stub with no scanner or node model at all; the coverage
  gate is recorded upfront, per user instruction, so it shapes the parser design rather than
  being retrofitted later

### 2026-08-28 (v0.1.0, fill in AGENTS.md project details)

- replaced placeholder Mission Statement, Technology Stack, Development Guidelines, and Testing
  sections in AGENTS.md with actual RedBook facts (Swift 6 / SPM / XCTest, two-layer AST,
  hand-written parsers, module dependency graph, phased org/Markdown scope)
- rationale: AGENTS.md was still the generic slopctl template with unfilled brackets; the real
  project decisions already existed in Docs/redbook_software_design.md and Package.swift, so
  init-session pulled them in rather than leaving the file uninformative
- noted this directory is not yet a git repository and has no license specified

### 2025-10-05 (v0.1.0, initial setup)

- initial AGENTS.md setup
- established core coding standards and conventions
- defined repository structure and governance principles
