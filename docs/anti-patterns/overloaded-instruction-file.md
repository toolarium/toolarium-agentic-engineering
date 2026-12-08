# Overloaded instruction file

- **Status:** adopted
- **Applies to:** generic, claude-code
- **Last verified:** 2026-12-08 (Claude Code 2.1.310)

## Symptoms

- The instruction file (`CLAUDE.md`, `AGENTS.md`) is hundreds of lines long and keeps growing.
- It contains step-by-step procedures, long reference material, directory listings and framework basics.
- Every mistake the agent made once has left a new line, often in capital letters; nothing is ever removed.
- Some instructions contradict each other or describe a state of the project that no longer exists.
- The agent "forgets" or ignores rules that are clearly in the file.

## Why it happens

- **Adding is cheap, removing feels risky.** A new line fixes today's problem; deleting an old one might break
  something nobody remembers.
- **One file for everything.** There's no obvious place for procedures, scoped rules or enforcement, so everything
  lands in the always-loaded file.
- **Instructions as enforcement.** Rules that must always hold are written down instead of being enforced, and
  repeated louder when they aren't followed.
- **No owner and no review.** The file changes with every session but is never reviewed as a whole.

## How to detect

- Line count: for Claude Code, the documented target is under 200 lines per `CLAUDE.md`.
- `/context` shows a large share of the window taken by instruction files before any work starts.
- Content that the repository already shows (directory trees, dependency lists) or that is only needed for one
  task (release steps, API references).
- Rules the agent repeatedly breaks despite their being in the file — a sign of dilution or contradiction.

## How to avoid

- Keep only what the agent can't derive and needs in every session —
  [Keep the instruction file lean](../practices/keep-instruction-file-lean.md).
- Move procedures into skills, area-specific rules into scoped rules, details into linked docs —
  [Skills](../harness/skills.md), [Context and memory](../harness/context-and-memory.md).
- Enforce must-hold rules in the harness and leave one line in the file —
  [Enforce must-hold rules in the harness](../practices/enforce-rules-in-the-harness.md).
- Share one lean file across agents instead of several growing ones —
  [Keep shared instructions in AGENTS.md](../practices/shared-instructions-in-agents-md.md).
- Prune whenever you add, and review the file like code.

## Example from this repository

This repository's instructions were split instead of growing: shared rules in a 115-line `AGENTS.md`, a 13-line
`CLAUDE.md` that imports it, the practice template moved into the `new-practice` skill (loaded only when a practice
is created), the script style moved to `docs/conventions/`, and rules such as "never commit", "never read
credentials" and "no question dialogs" enforced by deny rules and hooks instead of being repeated in prose.

## Related

- Principles: [Context is a scarce resource](../principles/context-is-a-scarce-resource.md), [Enforce deterministically where possible](../principles/enforce-deterministically.md)
- Practices: [Keep the instruction file lean](../practices/keep-instruction-file-lean.md), [Enforce must-hold rules in the harness](../practices/enforce-rules-in-the-harness.md), [Keep shared instructions in AGENTS.md](../practices/shared-instructions-in-agents-md.md)
- Harness: [Context and memory](../harness/context-and-memory.md), [Skills](../harness/skills.md)
