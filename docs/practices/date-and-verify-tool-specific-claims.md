# Date and verify tool-specific claims

- **Status:** adopted
- **Applies to:** generic, claude-code
- **Last verified:** 2026-12-08 (Claude Code 2.1.310)

## Context

Agent tools change monthly: settings get renamed, defaults change, features appear and disappear. A statement like
"hooks receive field X" or "the sandbox doesn't run on Windows" can be true today and wrong after the next release.
Agents make this worse: they write fluent, confident documentation from memory — including details that never
existed or have since changed. Undated, unverified tool knowledge silently turns into misinformation.

## Practice

- **Verify against the official documentation before writing** any tool-specific statement — setting names,
  defaults, limits, version requirements. Agents fetch the docs page rather than answering from memory.
- **Date it.** Every document with tool-specific content carries `Last verified: YYYY-MM-DD (<tool> <version>)`.
- **Cite the source** — link the documentation page the statement comes from.
- **Mark what isn't verified.** If a detail comes from general knowledge or couldn't be checked, say so in the text.
- **Separate it.** Keep tool-specific statements in their own section, so they can be re-verified without touching
  the generic part.
- **Re-verify on touch.** When editing a document, re-check its tool-specific claims and update the date — don't
  copy stale claims forward.
- **Enforce the date.** Let a check reject documents without a valid `Last verified` date.

## Rationale

Implements [ADR 0001](../adr/0001-scope-and-principles.md) principle 7 (evidence over opinion) and supports
principle 8 (vendor-neutral core — the separated tool sections are the parts that need re-verification).

- Official documentation is the only authoritative source for a tool's current behavior.
- A date plus version makes staleness visible and tells readers how far to trust a statement.
- Agents verify reliably when the workflow requires it; from memory, they confidently reproduce outdated details.

**Evidence in this repository:**

- Every Claude Code statement in `docs/harness/` was fetched and checked against `code.claude.com/docs` while
  writing, and each file carries `Last verified: 2026-12-08 (Claude Code 2.1.310)`.
- Verification changed the content: the docs showed that the sandbox doesn't run on native Windows, that
  `auto` mode doesn't ask for reads outside the project, and that `Stop` hooks receive `stop_hook_active` — each of
  which shaped the settings and hooks.
- Where the docs weren't checked (e.g. `claude -p`, `/compact` in the first harness draft), this was stated
  explicitly.
- The `check-doc-header.sh` hook rejects practice, principle and harness files without a valid `Last verified` date.

## Example

Header and a verified, sourced statement:

```markdown
- **Last verified:** 2026-12-08 (Claude Code 2.1.310)

...

The sandbox runs on macOS, Linux and WSL2 — not on native Windows.
Source: <https://code.claude.com/docs/en/sandboxing>.
```

Instruction for the agent (instruction file or skill):

```markdown
- Verify every tool-specific statement against the official docs before writing it; link the source.
- Mark anything you could not verify. Update `Last verified` when you re-check a document.
```

## Anti-patterns

- **Docs from memory** — the agent writes setting names and defaults without checking.
- **Undated tool advice** — nobody knows which version a statement refers to.
- **Date bumping** — updating `Last verified` without actually re-checking.
- **Copy-forward** — moving old claims into new documents unverified.
- **Mixed sections** — generic and tool-specific statements interleaved, so re-verification touches everything.

## Related

- [Enforce must-hold rules in the harness](enforce-rules-in-the-harness.md) — the header hook enforces the date
- Skill: `/new-practice` requires verification of tool-specific claims
- Principles: [Evidence over opinion](../principles/evidence-over-opinion.md), [Vendor-neutral core, vendor-specific adapters](../principles/vendor-neutral-core.md)
