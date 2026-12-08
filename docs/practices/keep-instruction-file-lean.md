# Keep the instruction file lean

- **Status:** adopted
- **Applies to:** generic, claude-code
- **Last verified:** 2026-12-08 (Claude Code 2.1.310)

## Context

Every coding agent reads a project instruction file (`CLAUDE.md`, `AGENTS.md`, …) at the start of every session.
It is the most-loaded piece of context in a project — and the one that tends to grow without limit: every
surprise, correction and preference gets appended "just in case". Over time it becomes long, partly outdated and
contradictory, and the agent follows it less reliably.

## Practice

- **Only what the agent can't derive and needs in every session:** purpose, conventions, key commands,
  boundaries. Leave out what the code, the git history or other docs already show.
- **Keep it short** — for Claude Code, under 200 lines.
- **Link instead of inlining.** Move details into docs and reference them; move procedures into skills; move rules
  for one area into path-scoped rules.
- **Enforce, don't repeat.** A rule that must always hold goes into a hook or permission rule; the instruction
  file only mentions that it exists.
- **Prune when you add.** On every change, remove what is outdated or now enforced elsewhere; look for
  contradictions.
- **Review it like code** — changes to the instruction file change the behavior of every session.

## Rationale

Implements [ADR 0001](../adr/0001-scope-and-principles.md) principle 4 (context is a scarce resource) and
supports principle 3 (enforce deterministically where possible).

- Longer instruction files consume more context and **reduce adherence**; contradictory instructions are resolved
  arbitrarily. Anthropic recommends under 200 lines per CLAUDE.md
  ([memory docs](https://code.claude.com/docs/en/memory)).
- **Imports don't help with size**: `@path` imports organize a file, but the imported content loads together
  with it and costs the same context.
- The project-root instruction file **survives compaction** (it is re-read from disk), so it is the right place
  for the few rules that must hold all session — another reason to reserve it for those
  ([context-and-memory](../harness/context-and-memory.md)).

**Evidence in this repository:** this repository's instructions are [AGENTS.md](../../AGENTS.md) (115 lines,
shared by all agents) plus a 13-line [CLAUDE.md](../../CLAUDE.md) that imports it. The practice
template was moved into the `new-practice` skill (loaded only when a practice is created), the script style into
[docs/conventions/bash-scripts.md](../conventions/bash-scripts.md), and the header rules are enforced by a hook
instead of being repeated.

## Example

Decide per line where it belongs:

| Content | Where it goes |
|---|---|
| "Run tests with `npm test`; lint with `npm run lint`" | Instruction file |
| "API handlers in `src/api/` validate input with zod" | Path-scoped rule for `src/api/**` |
| 40-line release procedure | Skill (`/release`) |
| "Never edit generated files in `gen/`" | Deny rule or `PreToolUse` hook; one line in the instruction file |
| Architecture overview | `docs/architecture.md`, linked from the instruction file |
| "We switched from REST to gRPC in 2024" | Git history / ADR — not in the instruction file |

A lean instruction file section:

```markdown
## Commands
- Build: `./gradlew build` · Test: `./gradlew test` · Single test: `./gradlew test --tests <Class>`

## Conventions
- Scripts are Bash only, see docs/conventions/bash-scripts.md.
- Generated code in `gen/` is never edited by hand (enforced by a hook).
```

For Claude Code: check the size and what is loaded with `/context`; `/memory` opens the loaded files.

## Anti-patterns

- **Append-only growth** — adding a line after every mistake, never removing one.
- **Restating the obvious** — directory listings, framework basics, what the code already shows.
- **Procedures in the always-on file** — step-by-step workflows that are needed once a week.
- **Imports as a size fix** — splitting the file into imports without reducing what is loaded.
- **Prose instead of enforcement** — "NEVER do X" in capital letters instead of a hook or deny rule.
- **Personal preferences in the shared file** — those belong in `CLAUDE.local.md` or `~/.claude/CLAUDE.md`.

## Related

- [Context and memory](../harness/context-and-memory.md)
- [Skills](../harness/skills.md) — where procedures go
- [Hooks](../harness/hooks.md) and [Permissions](../harness/permissions.md) — where must-hold rules go
- Principles: [Context is a scarce resource](../principles/context-is-a-scarce-resource.md), [Enforce deterministically where possible](../principles/enforce-deterministically.md)
