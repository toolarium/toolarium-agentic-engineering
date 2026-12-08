# Done without verification

- **Status:** adopted
- **Applies to:** generic
- **Last verified:** 2026-12-08

## Symptoms

- The agent reports "done", "fixed" or "should work" — but no test, build or run is visible in the session.
- The report lists what was changed, not what was proven.
- Failed or skipped checks are missing from the summary, or are mentioned only in passing.
- The change "works" until the first real run, a CI build or a reviewer finds the problem.

## Why it happens

- **Plausibility feels like correctness.** Generated code and summaries read convincingly, to the agent and to
  the human.
- **No stop condition.** Without defined verification criteria, "the model thinks it's done" is the only signal that
  ends the loop.
- **Missing feedback.** The agent doesn't know how to build or test the project, or the checks are too slow to run.
- **Self-review.** The agent re-reads its own work and confirms what it intended rather than what it wrote.
- **Passing tests that don't cover the case.** "All tests pass" is reported as proof, even when the tests never
  exercise the change.

## How to detect

- Ask for the evidence: which command ran, with what result? If there is none, it isn't verified.
- Compare the report with the session: every "verified" claim should correspond to an actual check.
- Watch for hedging words — "should", "probably", "I believe this fixes" — in completion reports.
- Track how often problems surface after "done" (CI failures, review findings, reopened tasks).

## How to avoid

- Define verification before implementing — [Plan → implement → verify](../practices/plan-implement-verify.md).
- Make checks fast and their commands known — [Give the agent fast, precise feedback](../practices/fast-precise-feedback.md).
- Gate completion deterministically, e.g. a hook that blocks finishing while tests fail —
  [Layered verification gates](../patterns/layered-verification-gates.md).
- Let an independent reviewer check the result — [Writer–reviewer loop](../patterns/writer-reviewer-loop.md).
- Require reports to state what was verified, how, and what was not.

## Example from this repository

The Windows setup script passed all 25 of its own tests and was reported as working. An independent reviewer then
found 10 valid problems, including settings of the wrong type being reported as success without applying any rule —
and, in a second round, a bug in the Bash reference script itself
([writer–reviewer experiment](../../experiments/2026-12-08-writer-reviewer-loop/README.md)). The tests passed, but
they didn't cover those cases: "all tests pass" was not the same as "verified".

Earlier, testing the doc-header hook before reporting it as done found that Windows paths were silently not
recognized ([plan → implement → verify](../practices/plan-implement-verify.md)).

## Related

- Principles: [Verification over trust](../principles/verification-over-trust.md), [Humans own intent and accountability](../principles/humans-own-intent-and-accountability.md)
- Practices: [Plan → implement → verify](../practices/plan-implement-verify.md), [Give the agent fast, precise feedback](../practices/fast-precise-feedback.md)
- Patterns: [Layered verification gates](../patterns/layered-verification-gates.md), [Writer–reviewer loop](../patterns/writer-reviewer-loop.md)
