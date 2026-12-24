# Keep shared instructions in AGENTS.md

- **Status:** adopted
- **Applies to:** generic, claude-code
- **Last verified:** 2026-12-08 (Claude Code 2.1.310)

## Context

Teams increasingly use more than one coding agent — different people prefer different tools, CI runs another, and
tools get replaced. Each tool has its own instruction file (`CLAUDE.md` and others). Maintaining the same
project knowledge in several files means they drift apart: one agent learns the new test command, another still uses
the old one, and contradictions creep in.

## Practice

- **Put shared project instructions in `AGENTS.md`** at the repository root — the vendor-neutral convention read by
  many coding agents: purpose, commands, structure, conventions, workflow, boundaries, overrides.
- **Keep tool-specific files thin.** A tool's own instruction file imports `AGENTS.md` and adds only what is specific
  to that tool.
- **Write it tool-neutral.** No tool-specific terms in `AGENTS.md` ("the agent", not a product name; "never commit",
  not a settings key).
- **Enforce per tool.** `AGENTS.md` describes the rules; each tool's configuration (permissions, hooks, sandbox)
  enforces them.
- **One source of truth.** When a command or convention changes, change it once in `AGENTS.md`.

## Rationale

Implements [ADR 0001](../adr/0001-scope-and-principles.md) principle 8 (vendor-neutral core, vendor-specific
adapters) and supports principle 4 (context is a scarce resource — one lean file instead of duplicated content).

- `AGENTS.md` is an open convention supported across coding agents (<https://agents.md>).
- Claude Code reads `AGENTS.md` directly when no `CLAUDE.md` exists (v2.1.277+), and `CLAUDE.md` can import it with
  `@AGENTS.md` ([memory docs](https://code.claude.com/docs/en/memory)).
- A single file can't drift from itself; duplicated files always do eventually.

**Evidence in this repository:** the vendor-neutral [AGENTS.md template](../../templates/generic/AGENTS.md) carries
the same workflow, boundaries and overrides as the Claude Code template, written without tool terms; the
[generic templates README](../../templates/generic/README.md) shows the thin-`CLAUDE.md` import. This repository
uses the split itself: [AGENTS.md](../../AGENTS.md) holds all shared instructions (115 lines, no tool terms);
[CLAUDE.md](../../CLAUDE.md) is 13 lines — `@AGENTS.md` plus the Claude Code skill and enforcement notes. The
override hook accepts Overrides entries in either file.

## Example

`AGENTS.md` — shared:

```markdown
## Commands
- Build: `cb build` · Test: `cb test -q`

## Boundaries
- Never commit, push or stash; propose a commit message, a human commits.
```

`CLAUDE.md` — thin adapter for Claude Code:

```markdown
@AGENTS.md

## Claude Code
- Enforcement: `.claude/settings.json` (deny rules, hooks).
```

## Anti-patterns

- **Parallel instruction files** — the same content maintained in `CLAUDE.md` and other agents' files.
- **Tool terms in AGENTS.md** — settings keys or product names that other agents don't understand.
- **AGENTS.md as enforcement** — assuming the file enforces rules; it only describes them.
- **Both files without import** — `AGENTS.md` and `CLAUDE.md` side by side, so Claude Code reads only `CLAUDE.md`
  and ignores `AGENTS.md`.

## Related

- Template: [templates/generic/AGENTS.md](../../templates/generic/AGENTS.md)
- [Keep the instruction file lean](keep-instruction-file-lean.md), [Context and memory](../harness/context-and-memory.md)
- Principles: [Vendor-neutral core, vendor-specific adapters](../principles/vendor-neutral-core.md), [Context is a scarce resource](../principles/context-is-a-scarce-resource.md)
