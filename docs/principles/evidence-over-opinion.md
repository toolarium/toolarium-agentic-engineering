# Principle 7 — Evidence over opinion

- **Status:** adopted
- **Applies to:** generic
- **Last verified:** 2026-12-08

## Principle

Practices are backed by evidence — official sources, experiments, evals or concrete examples — not by belief or
popularity. Claims are dated and re-validated as tools and models change; unvalidated ideas are marked as such.

## Context

Agentic engineering is young and moves fast. Advice spreads quickly — blog posts, threads, "10 tips" — and much of
it is anecdotal, tool-version-specific or already outdated. Tools change behavior between releases; what was true
for one model may not hold for the next. Without evidence and dates, a knowledge base turns into folklore that
nobody can check or update.

## What it means in practice

- **Cite the source.** Tool-specific behavior is verified against official documentation before it is written down.
- **Measure when it matters.** Claims about effectiveness are backed by an experiment or eval with recorded setup,
  numbers and limits.
- **Show it in practice.** Where possible, the repository itself demonstrates the practice ("Evidence in this
  repository").
- **Date everything tool-specific.** Every such claim carries a `Last verified` date and tool version.
- **Label uncertainty.** Unvalidated ideas stay `draft`; unverified details are marked as unverified.
- **Re-validate.** When touching a document, re-check its stale claims instead of copying them forward.

## Rationale

- Evidence makes practices checkable — and therefore correctable when they turn out wrong.
- Dates make staleness visible in a field where tool behavior changes monthly.
- Measuring reveals surprises that opinion misses.

## Example

In this repository:

- Every Claude Code statement in `docs/harness/` was checked against the official documentation and carries
  `Last verified: 2026-12-08 (Claude Code 2.1.310)`.
- The practice *Delegate noisy work to subagents* first cited only Anthropic's numbers; the
  [research subagent experiment](../../experiments/2026-12-08-research-subagent-context/README.md) added our own
  measurement (~25,900 tokens consumed, ~750 returned) including its limits.
- Where details were taken from general knowledge instead of the docs, this was stated explicitly.

## Anti-patterns

- **Folklore** — "everyone does it this way" without a source or a test.
- **Undated tool advice** — statements whose version and date nobody knows.
- **Copy-forward** — carrying old claims into new documents without re-checking.
- **Overclaiming** — presenting one run or one anecdote as a general result.

## Related

- [ADR 0001 — Scope and principles](../adr/0001-scope-and-principles.md)
- Practices: [Date and verify tool-specific claims](../practices/date-and-verify-tool-specific-claims.md), [Test templates in your own repo first](../practices/test-templates-in-own-repo.md)
- [Experiments](../../experiments/), [Evals](../../evals/)
- Skill: `/new-practice` requires evidence and verification of tool-specific claims
