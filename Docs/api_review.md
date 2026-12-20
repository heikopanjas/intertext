# Intertext API review

Reviewed 2026-12-03 at v0.15.0, at the end of Phase K. No release has been tagged yet, so this review covers the public API of the `Intertext` product as the first release would ship it. Repeat it before every release: list what changed since the previous one, and say whether a client has to change code.

Policy before 1.0: a source-breaking change bumps MINOR, any other new API bumps MINOR, and fixes bump PATCH (see `AGENTS.md`, Semantic Versioning). Types and functions marked `package` aren't public API; they connect the package's own modules and can change in any release.

## Source-breaking changes since v0.5.0

| Version | Change | What a client does |
|---|---|---|
| 0.6.0 | `StyleRule` takes `TextStyleOverrides` and `BlockStyleOverrides`; `TextStyle` lost paragraph spacing | Build rules from overrides; use `BlockStyle` margins |
| 0.8.0 | `IntertextIndex` keyed by `FileKey`; `LinkTarget` gained `section`, `anchor`, and `fragment` and lost `path`; `ReferenceTarget` removed; `HeadingID` and `FragmentID` moved to `IntertextIndex` | Switch on the new cases; import `IntertextIndex` |
| 0.9.0 | `QuotedReference` became `Transclusion`; `EditorModel.quotedReferences` became `transclusions`; `TransclusionDisplayMode` and `TransclusionSelection` moved to `IntertextCore` | Rename |
| 0.13.0 | New cases `SourceFormat.text` and `.code`, `Block.verbatim`, `StyleSelector.verbatim`, `PresentationBlockKind.verbatim`; `.txt` files no longer throw `unsupportedFormat` | Add the cases to exhaustive switches |
| 0.15.0 | No source break. `PresentationSnapshot.blocks`, `content`, and `diagnostics` are computed on each read, in O(n); a snapshot's diagnostics come segment by segment, with a header diagnostic inside its segment instead of first | Read single blocks through `block(at:)`; don't depend on diagnostic order across segments |

Everything else since v0.5.0 is additive: new targets (`IntertextWorkspace`, `IntertextText`, `IntertextPresentation`, `IntertextCode`, `IntertextHost`), new methods, and new conformances (`Codable` on `TextReplacement` and `SourceRevision`, `Hashable` on `DiagnosticSeverity`).

## Findings to settle before 1.0

1. **Exhaustive public enums.** `Block`, `Inline`, `SourceFormat`, `StyleSelector`, `PresentationBlockKind`, `RunDecoration`, `LinkTarget`, and `Anchor` will gain cases as org and Markdown support grows (tables, block quotes, images). Without library evolution, every new case breaks a client's exhaustive `switch`. Either keep bumping MINOR for each, or document that clients should add a `default` case. Decide before 1.0, since after it each new case would need a MAJOR bump.
2. **`EditorModel`.** The data model from before `EditingSession` still ships in `IntertextEditor`. Nothing in the engine uses it. Remove it, or state what it is for.
3. **Mixed error styles.** `Workspace.update(file:source:)` throws untyped errors, while `Workspace.parse(_:as:)`, `EditingSession`, and `LiveWorkspace` use typed throws. Making `update` throw `WorkspaceError` costs callers nothing and makes the API uniform.
4. **Two language types.** `SourceIdentity.language` is a `String`, while `IntertextCode` has `CodeLanguage`. The string is right for documents of languages Intertext doesn't know; document that it is a language-server identifier.
5. **Whole-value reads on snapshots.** `PresentationSnapshot.blocks`, `content`, and `diagnostics` cost O(n) on every read. They are documented as such, but a frontend that reads `blocks` on each keystroke loses what incremental analysis gained. Keep them, and point frontends to `blockCount` and `block(at:)`.

## Draft notes for the first release

Intertext is a headless Swift 6 engine for org-mode and Markdown, with verbatim plain text and source code alongside. It has no frontend; editors render what it produces.

- Loss-preserving org and Markdown parsers, and a shared semantic `Document` for both
- User style rules resolved into complete, platform-neutral text and block styles
- A workspace index with cross-document links, backlinks, broken-link reports, stable IDs, move plans, fragments, and live read-only transclusion
- Exact source storage with fast edits and UTF-8, UTF-16, and line conversions
- Headless editing sessions: commands, multiple views, input-method composition, grouped undo, and atomic change sets across documents
- Presentation snapshots that map every rendered character back to the source, updated incrementally: a typed character in a 1 MiB document reaches an updated presentation in about 1.3 ms at the 95th percentile
- A live workspace for hosts: load, save, conflict detection for files changed on disk, and crash recovery journals the host persists
- macOS only; Linux and Windows are postponed
