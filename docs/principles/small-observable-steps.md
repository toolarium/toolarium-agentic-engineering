# Principle 6 — Small, observable steps

- **Status:** adopted
- **Applies to:** generic
- **Last verified:** 2026-12-08

## Principle

Agents work in increments that can be inspected, tested and rolled back one at a time. Each step is small enough
for a human to review in minutes and leaves the system in a verifiable state.

## Context

Agents can produce large amounts of change quickly — whole features, sweeping refactorings, dozens of files in one
go. Large changes are hard to review, hard to test in isolation and hard to undo selectively. A mistake early in a
big change gets built upon, and by the time it surfaces, untangling it costs more than the change saved. Reviewers
facing a huge diff stop reading and start trusting.

## What it means in practice

- **Split work into reviewable units.** One concern per step; each step builds and passes its checks.
- **Make progress visible.** The agent reports what each step changed and verified; the working tree or a
  checkpoint shows exactly what happened.
- **Stop at decision points.** When a step reveals something unexpected, pause and re-plan instead of pushing on.
- **Keep steps reversible.** Each step can be discarded without losing the others — separate commits by the human,
  branches, worktrees.
- **Match step size to risk.** Familiar, low-risk changes can be larger; unfamiliar or critical areas get smaller
  steps and more checkpoints.

## Rationale

- Small steps localize errors: when a check fails, the cause is in the last step.
- Review quality drops with diff size; small diffs get real review
  ([principle 1](humans-own-intent-and-accountability.md)).
- Each step is a verification point ([principle 2](verification-over-trust.md)) and a cheap rollback point
  ([principle 5](least-privilege-and-reversibility.md)).

## Example

This repository was built in small, observable steps: each harness document, practice and principle was written as
one unit, reviewed by the maintainer, set to `adopted`, and committed by the maintainer with its own message. When
the maintainer spotted an issue — Python instead of Bash, `ask` instead of `deny` for commits, credentials readable
but still writable — it was corrected in the next small step instead of being buried in a large batch.

## Anti-patterns

- **Big-bang changes** — a whole feature or refactoring delivered as one massive diff.
- **Mixed concerns** — formatting, refactoring and behavior changes in the same step.
- **Pushing through surprises** — continuing after unexpected results instead of re-planning.
- **Invisible progress** — long agent runs with no intermediate reporting or checkpoints.

## Related

- [ADR 0001 — Scope and principles](../adr/0001-scope-and-principles.md)
- Practices: [Plan → implement → verify](../practices/plan-implement-verify.md)
- Harness: [Agent loop](../harness/agent-loop.md)
