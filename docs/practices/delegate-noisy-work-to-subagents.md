# Delegate noisy work to subagents

- **Status:** adopted
- **Applies to:** generic, claude-code
- **Last verified:** 2026-12-08 (Claude Code 2.1.310)

## Context

Some work produces far more output than insight: searching a large codebase, reading many files to answer one
question, scanning logs, researching documentation. Done in the main session, all of it lands in the main context —
and stays there. The session fills up, compaction kicks in earlier, and the details that matter for the actual task
get crowded out or summarized away.

## Practice

- **Delegate work whose process is noisy but whose result is small** — broad searches, multi-file research,
  log and documentation analysis, independent reviews — to a subagent with its own context.
- **Write a self-contained brief:** goal, relevant context, scope, and the exact output wanted. The subagent does
  not see the conversation.
- **Ask for a condensed result:** the answer, file references, a verdict — not a narrative of everything read.
- **Give the subagent only the tools it needs** — research and review are read-only.
- **Verify what matters** before acting on it; a summary can be incomplete or wrong.
- **Keep in the main session** what needs back-and-forth with the human or what is small enough to do directly.

## Rationale

Implements [ADR 0001](../adr/0001-scope-and-principles.md) principle 4 (context is a scarce resource) and supports
principles 2 (verification over trust) and 5 (least privilege).

- A subagent works in its own context window; only its result returns to the main session
  ([subagents](../harness/subagents.md)).
- Anthropic's context-window walkthrough shows the effect: a research subagent used ~9,900 tokens in its own
  window and returned a ~420-token summary to the main session
  ([context window docs](https://code.claude.com/docs/en/context-window)).
- Compaction loses detail; keeping noise out of the main context delays it
  ([context and memory](../harness/context-and-memory.md#compaction)).

**Evidence in this repository:** the
[research subagent experiment](../../experiments/2026-12-08-research-subagent-context/README.md) delegated a
question across 13 documents: the subagent used ~25,900 tokens, the main session received ~750 — about 1 : 35,
with a correct, spot-checked result. The same idea was applied while writing the harness docs: large documentation
pages were fetched into files and searched, with only relevant excerpts entering the main context.

## Example

A brief that works without the conversation:

```text
Find every place where the payment client is retried or wrapped in a retry helper.
Context: we are adding retry logic in src/payment/client.ts and must not retry twice.
Scope: src/ only; ignore tests and generated code in gen/.
Return: a list of file:line with one sentence each on what is retried and under which condition.
No code changes.
```

**In Claude Code:** a read-only research subagent in `.claude/agents/researcher.md`:

```markdown
---
name: researcher
description: Read-only codebase and documentation research. Use proactively for broad searches or questions that require reading many files.
tools: Read, Glob, Grep, WebFetch
model: haiku
---

Answer the question in the brief. Read as much as needed, return as little as possible:
the answer, file:line references, and open uncertainties. Never edit files.
```

The built-in `Explore` subagent covers plain code search without any setup.

## Anti-patterns

- **"Look into this"** — a brief without context or output format; the subagent guesses.
- **Delegating the conversation** — handing off tasks that need the human's input along the way.
- **Relaying unchecked** — passing a subagent's claims on as facts.
- **Verbose returns** — subagents returning full file contents, moving the noise back into the main context.
- **Delegating trivia** — the brief costs more than doing the work directly.

## Related

- [Subagents](../harness/subagents.md), [Context and memory](../harness/context-and-memory.md)
- [Keep the instruction file lean](keep-instruction-file-lean.md) — the same principle for always-loaded context
- Principles: [Context is a scarce resource](../principles/context-is-a-scarce-resource.md), [Verification over trust](../principles/verification-over-trust.md), [Least privilege and reversibility](../principles/least-privilege-and-reversibility.md)
- Patterns: [Research fan-out with subagents](../patterns/research-fan-out.md), [Writer–reviewer loop](../patterns/writer-reviewer-loop.md)
