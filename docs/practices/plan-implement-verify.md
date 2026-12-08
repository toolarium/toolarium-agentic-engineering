# Plan → implement → verify

- **Status:** adopted
- **Applies to:** generic, claude-code
- **Last verified:** 2026-12-08 (Claude Code 2.1.310)

## Context

Asked to "just do it", an agent jumps straight into editing: it solves the problem it assumed, not the one that
was meant, touches more than needed, and declares success without evidence. Mistakes surface late — in review or
production — when they are expensive to fix.

## Practice

Work in three explicit phases, sized to the task:

1. **Plan** — explore before changing anything: read the relevant code and docs, then state the approach, the
   files affected, open questions and **how success will be verified**. A human reviews the plan before
   implementation starts.
2. **Implement** — carry out the agreed plan in small steps. When reality diverges from the plan, stop and
   re-plan instead of improvising silently.
3. **Verify** — prove the result against the criteria defined in the plan: run tests, build, linters, try the
   change for real. Report what was verified and how — and what was not.

Scale it to the task: a one-line fix needs no written plan, but it still needs verification. The bigger, riskier
or less clear the task, the more the plan phase pays off.

## Rationale

Implements [ADR 0001](../adr/0001-scope-and-principles.md) principles 2 (verification over trust),
6 (small, observable steps) and 1 (humans own intent).

- **Plan review is the cheapest place to correct.** A wrong assumption caught in a five-line plan costs a
  sentence; caught after implementation it costs the whole change.
- **Defining verification up front** turns "the model says it's done" into an explicit stop condition
  ([agent loop](../harness/agent-loop.md#properties-that-matter)).
- **Verification closes the feedback loop.** The agent can only self-correct when it observes real results.

**Evidence in this repository:**

- Every document was drafted, reviewed by the maintainer and only then set to `adopted`.
- Claude Code behavior was checked against the official docs before being written down.
- The header-check hook was tested against valid and deliberately broken files before being reported as done —
  and that test **found a real bug**: Windows paths were not recognized, so broken files passed silently.
  Without the verify step the hook would have shipped with this bug.

## Example

A plan the human can review in a minute:

```markdown
## Plan: add retry to the payment client

Approach: wrap `PaymentClient.charge()` with exponential backoff (3 attempts) for 5xx and timeouts only.
Files: `src/payment/client.ts`, `src/payment/client.test.ts`
Not changed: idempotency handling (already present via request id).
Open question: should 429 be retried too?
Verification:
- new unit tests for 5xx retry, timeout retry, no retry on 4xx
- `npm test` and `npm run lint` pass
```

**In Claude Code:**

- **Plan:** use plan mode (permission mode `plan`) — Claude explores read-only and presents a plan for approval
  before editing. The approved plan is re-injected after compaction.
- **Verify:** give Claude the commands to run (in `CLAUDE.md`), and optionally a `Stop` hook that blocks finishing
  while tests fail ([hooks](../harness/hooks.md)).

## Anti-patterns

- **Implementation first** — editing before reading the code and understanding the task.
- **Plans without verification criteria** — "done" stays a matter of opinion.
- **Silent plan drift** — the implementation quietly diverges from the approved plan.
- **"Should work"** — reporting success without having run anything; or hiding failed or skipped checks.
- **Ceremony for trivia** — written plans for one-line changes.

## Related

- [Agent loop](../harness/agent-loop.md) — stop conditions and feedback signals
- [Permissions](../harness/permissions.md) — plan mode
- [Enforce must-hold rules in the harness](enforce-rules-in-the-harness.md) — e.g. a `Stop` hook as verification gate
- Principles: [Verification over trust](../principles/verification-over-trust.md), [Small, observable steps](../principles/small-observable-steps.md), [Humans own intent and accountability](../principles/humans-own-intent-and-accountability.md)
- Patterns: [Layered verification gates](../patterns/layered-verification-gates.md), [Writer–reviewer loop](../patterns/writer-reviewer-loop.md)
