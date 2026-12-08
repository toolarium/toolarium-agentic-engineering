# Principle 4 — Context is a scarce resource

- **Status:** adopted
- **Applies to:** generic
- **Last verified:** 2026-12-08

## Principle

What enters the model's context window is designed deliberately. Every token competes for the model's attention and
costs time and money on every call — so the context holds what the current task needs, and little else.

## Context

The context window is the agent's entire working memory: instructions, conversation, file contents, tool results.
Even large windows fill up during real work, and long before they are full, quality degrades — the model attends
less reliably to what matters when it is surrounded by what doesn't. When the window is full, the harness
summarizes it, and details are lost.

## What it means in practice

- **The more often something loads, the shorter it must be.** Always-on instructions are lean; procedures load on
  demand; references are linked, not inlined.
- **Load by relevance.** Scoped rules for parts of the codebase, skills for procedures, tool definitions found on
  demand.
- **Isolate noise.** Searches and large reads run in subagents; only results return.
- **Keep output tight.** Tools and checks return what the next decision needs — failures, not full logs.
- **One task per session.** Start fresh for unrelated work instead of carrying old context along.
- **Put must-survive rules where they survive.** Rules that must hold all session belong in the always-loaded
  instruction file, not in conversation or scoped context that compaction summarizes away.

## Rationale

- Longer instruction files reduce adherence; contradictory context is resolved arbitrarily
  ([context and memory](../harness/context-and-memory.md)).
- Every token in context is paid for on every model call, in latency and cost.
- Compaction loses detail; a clean context delays it and keeps what matters intact.

## Example

In this repository:

- `CLAUDE.md` is under 100 lines; the practice template lives in a skill, the script style in
  `docs/conventions/`, and the header rules in a hook — none of it is loaded until needed.
- The research subagent experiment kept ~25,900 tokens of reading out of the main session and returned ~750
  ([experiment](../../experiments/2026-12-08-research-subagent-context/README.md)).
- Large documentation pages were fetched into files and searched instead of being loaded whole.

## Anti-patterns

- **[Overloaded instruction files](../anti-patterns/overloaded-instruction-file.md)** — everything "just in case", always loaded.
- **Firehose tools** — full logs, whole files, entire API responses dumped into context.
- **Endless sessions** — many unrelated tasks in one conversation.
- **Critical rules in transient context** — stated once in chat, lost at compaction.

## Related

- [ADR 0001 — Scope and principles](../adr/0001-scope-and-principles.md)
- Practices: [Keep the instruction file lean](../practices/keep-instruction-file-lean.md), [Delegate noisy work to subagents](../practices/delegate-noisy-work-to-subagents.md), [Give the agent fast, precise feedback](../practices/fast-precise-feedback.md), [Keep shared instructions in AGENTS.md](../practices/shared-instructions-in-agents-md.md)
- Patterns: [Research fan-out with subagents](../patterns/research-fan-out.md), [Writer–reviewer loop](../patterns/writer-reviewer-loop.md)
- Harness: [Context and memory](../harness/context-and-memory.md), [Skills](../harness/skills.md),
  [Subagents](../harness/subagents.md)
