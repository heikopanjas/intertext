# Design review brief: Intertext

## Goal

Review the Intertext software design for gaps and inconsistencies. Report findings only. Do not edit any file, do not commit, and do not reopen decisions listed as settled below.

## Context

Intertext is a headless Swift 6 engine for org-mode and Markdown documents. It parses source into a loss-preserving syntax tree, normalizes it into a semantic document, resolves user-defined typography rules, and will add cross-document links, fragments, transclusion, and a UI-free editing engine. The repository is at `/Users/heiko/_devel/_me/intertext`, branch `develop`, commit `fe30447`.

Read, in this order:

1. `AGENTS.md`: project conventions. Read it fully, but ignore its instructions about making changes and committing; this review is read-only.
2. `Docs/intertext_software_design.md`: the design under review, about 1200 lines.
3. `Docs/editor_foundation_handoff.md`: an older hand-off record with two dated update notes at the top. Most of its Linux, Windows, transport, and frontend material is marked postponed or out of scope.
4. `README.md`: the public summary.
5. `UPDATES.md`: the decision log, newest first. The 2026-12-03 entries explain today's decisions and their reasons.
6. `Sources/` and `Tests/`: the current code. Use them to check claims the design makes about the current state.

## Settled decisions (don't argue with these)

All made on 2026-12-03 and recorded in the design doc and `UPDATES.md`:

- **Document identity:** stable in-file IDs (org file-level `:PROPERTIES:` drawer, Markdown front matter `id`), assigned automatically. Paths are only a lookup key.
- **Headings and fragments** share the ID namespace with documents. Their IDs are assigned on demand. Markdown uses a trailing `<!-- id: … -->` comment; org uses heading drawers and `#+ATTR_INTERTEXT: :id`.
- **Link resolution:**
  - exact paths, relative to the linking document;
  - path links stay within one workspace root, and `id:` links cross roots;
  - anchors (`#slug`, `::*Title`, `::#custom-id`, `::name`) resolve to `.anchor`.
- **One `LinkTarget` type** for links and transclusions. `ReferenceTarget` and the `path` case go away.
- **Rename and move** produce link-rewriting edits that the host applies after the user confirms.
- **Transclusion** (formerly "quoted inclusion"):
  - syntax: `#+TRANSCLUDE:` in org, and a link plus `<!-- transclude … -->` in Markdown;
  - always live and read-only;
  - nested transclusion expands up to a depth limit;
  - the display mode comes from style rules, and the source may override it.
- **Front matter:** a flat YAML subset with no dependency.
- **Platform:** macOS only for now. Linux and Windows are postponed, Milestone 1 is postponed, and the transport evaluation is postponed.
- **Headless:** Intertext contains no terminal or graphical UI. Milestone 5 is removed, and style resolution yields platform-neutral values.
- **Roadmap:** two tracks. The engine track (Phases 4 to 6) comes first; the editor track (Milestones 2 to 8) follows, joined at Milestone 7.

## Known issues (don't report these)

The design doc's "Known Open Issues" section lists gaps the maintainer already knows about. Don't report anything listed there. You may add detail to one of them if you find a concrete consequence the section doesn't mention.

Code that lags the design, such as `QuotedReference`, `ReferenceTarget`, and `LinkTarget.path`, is expected. Report a code mismatch only where the design describes the current state incorrectly.

## What to look for

- **Contradictions:** two places in the design, or the design and `AGENTS.md`, the README, or the hand-off, that say different things. Today's changes renamed and removed several concepts (quote vs transclusion, frontends, Linux, `AttributedString`), so look for leftovers.
- **Gaps:** behaviour the design implies but never specifies. Examples: an error case without a defined outcome, a type used but never defined, or an interaction between two features (IDs, anchors, transclusion, rename, roots, duplicates) that nothing covers.
- **Stale status:** statements about what exists, is implemented, or is next that don't match the code or the roadmap.
- **Ordering problems:** roadmap steps that depend on something scheduled later.
- **Ambiguity:** wording that two implementers could reasonably read differently.

Ignore style, tone, and formatting unless they cause ambiguity. Postponed Linux, Windows, and transport material is out of scope, except where it contradicts current plans.

## Output

A single report in Markdown:

1. **Findings**, ranked most severe first. For each finding give:
   - a short title;
   - its category: contradiction, gap, stale, ordering, or ambiguity;
   - its location as `file:line`, with a short quote;
   - what's wrong, and a concrete consequence for an implementer;
   - a suggested fix in one or two sentences.
2. **Questions for the maintainer:** decisions the design needs but can't settle from the text, each with the options you see.

Severity: **high** means an implementer would build the wrong thing or get stuck. **Medium** means two readings are plausible. **Low** means a cosmetic inconsistency that could still mislead. Report only findings you verified by reading the cited text. If you find nothing in a category, say so.
