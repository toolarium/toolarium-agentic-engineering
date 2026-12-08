# Experiment: context saved by a research subagent

- **Date:** 2026-12-08
- **Setup:** Claude Code 2.1.310, main session on Opus 5.5, built-in read-only `Explore` subagent
- **Validates:** [Delegate noisy work to subagents](../../docs/practices/delegate-noisy-work-to-subagents.md)

## Goal

Measure how much context a research subagent consumes versus how much it returns to the main session, on a
realistic question that requires reading many files.

## What was done

The main session delegated one question with a self-contained brief (goal, context, scope, return format, no code
changes, no reads outside the repository):

> Which of the nine principles of ADR 0001 are referenced by which documents in `docs/practices/` and
> `docs/harness/`, and which principles are referenced by no practice?

The subagent read ADR 0001, 5 practices and 7 harness documents.

## Results

| Measure | Value |
|---|---|
| Tokens used by the subagent (own context) | ~25,900 |
| Tool calls | 7 |
| Duration | ~22 s |
| Returned to the main session | ~3,000 characters ≈ 750 tokens |
| **Ratio returned / consumed** | **≈ 1 : 35** |

Quality: the returned table was spot-checked by the main session against the documents and was correct. The
subagent also reported its uncertainties ("implements" vs. "supports" mentions, indirect references) instead of
hiding them — as the brief required.

Side finding: principles 7 (evidence over opinion), 8 (vendor-neutral core) and 9 (dogfooding) are referenced by no
practice yet.

## Conclusion

For a read-heavy question with a small answer, delegation kept ~97 % of the consumed tokens out of the main context.
The brief's explicit return format was essential: it produced a compact table instead of file contents.
The claim was verified, not relayed — consistent with the practice's "verify what matters" rule.

Limits: one run, one question type, token counts as reported by Claude Code; the custom `researcher` template agent
was not used (the built-in `Explore` agent has the same read-only role).
