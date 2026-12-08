# Principle 2 — Verification over trust

- **Status:** adopted
- **Applies to:** generic
- **Last verified:** 2026-12-08

## Principle

Agent output is a claim until it is checked. Every result must be verifiable — by tests, builds, linters, evals,
running the change, or review — and is accepted only once it has been verified. Work that cannot be verified is not
done.

## Context

Agents produce plausible output fluently: code that looks right, summaries that sound right, reports that say
"done". Plausibility is not correctness. An agent can misunderstand the task, invent an API, miss an edge case, or
report success for a step it skipped — with the same confident tone as when it is right. Trust based on tone or on
past good results doesn't scale with the volume agents produce.

## What it means in practice

- **Define how to verify before starting.** The plan states the checks that will prove the result
  ([plan → implement → verify](../practices/plan-implement-verify.md)).
- **Prefer machine checks.** Tests, type checks, builds and linters verify fast and repeatably; human review covers
  what machines can't judge (intent, design, risk).
- **Run it, don't just read it.** A change is verified by executing it — not by the agent re-reading its own code.
- **Verify delegated work too.** A subagent's summary or a tool's output is a claim; check what matters before
  acting on it.
- **Report verification honestly.** State what was checked and how, and what was not checked — never imply a check
  that didn't run.

## Rationale

- Errors are cheapest when caught right after they are made; verification inside the loop gives the agent the
  signal to self-correct ([agent loop](../harness/agent-loop.md)).
- Verification turns "the model says it is done" into an objective stop condition.
- Humans can only own the result ([principle 1](humans-own-intent-and-accountability.md)) if they know what was
  actually proven.

## Example

In this repository:

- The doc-header hook was tested against deliberately broken files before being reported as done — the test found
  that Windows paths weren't recognized, a bug that would otherwise have shipped.
- The stop-hook template was tested with quote-containing output — the test found invalid JSON, fixed before
  release.
- The subagent experiment's result was spot-checked against the documents before being cited as evidence.

## Anti-patterns

- **"Should work"** — reporting success without having run anything.
- **Self-review only** — the agent re-reads its code and declares it correct.
- **Tests written to pass** — tests that mirror the implementation instead of the requirement.
- **Hidden gaps** — omitting failed or skipped checks from the report.
- **Relaying unchecked** — passing on a subagent's or tool's claim as fact.

## Related

- [ADR 0001 — Scope and principles](../adr/0001-scope-and-principles.md)
- Practices: [Plan → implement → verify](../practices/plan-implement-verify.md), [Give the agent fast, precise feedback](../practices/fast-precise-feedback.md), [Enforce must-hold rules in the harness](../practices/enforce-rules-in-the-harness.md), [Delegate noisy work to subagents](../practices/delegate-noisy-work-to-subagents.md), [Test templates in your own repo first](../practices/test-templates-in-own-repo.md)
- Patterns: [Layered verification gates](../patterns/layered-verification-gates.md), [Research fan-out with subagents](../patterns/research-fan-out.md), [Writer–reviewer loop](../patterns/writer-reviewer-loop.md)
- Harness: [Agent loop](../harness/agent-loop.md), [Hooks](../harness/hooks.md)
