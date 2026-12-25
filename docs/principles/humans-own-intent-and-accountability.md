# Principle 1 — Humans own intent and accountability

- **Status:** adopted
- **Applies to:** generic
- **Last verified:** 2026-12-08

## Principle

Agents execute; humans decide. A human defines the goal, approves significant steps, accepts the result and is
accountable for what ships. An agent never takes the decisions that carry responsibility on its own: what is
built, what is merged, what is released, what leaves the machine.

## Context

Agents are fast, tireless and often right — which makes it tempting to let them decide more and more. But an agent
has no accountability: it can't be asked later why something was done, it doesn't bear the consequences, and it
optimizes for the task as it understood it, not for the intent behind it. When nobody consciously owns a decision,
mistakes become nobody's fault and nobody's catch.

## What it means in practice

- **Intent comes from a human.** The agent may propose, clarify and challenge, but the goal and its priorities
  are set by a person.
- **Decision points stay with humans:** approving a plan, accepting a change, committing, pushing, releasing,
  sending anything outward. The harness enforces these points; they don't rely on the agent's restraint.
- **Accountability doesn't transfer.** "The agent wrote it" is never an excuse; whoever accepts the work owns it —
  which means reviewing it with the same care as a colleague's work.
- **Humans may override, and every override is recorded.** A human can relax a rule for a project; the agent never
  does so on its own. The override is written to the project's instruction file (date, rule, override, reason,
  who) in the same change, so it stays visible and reviewable.
- **The agent makes decisions visible.** It reports what it did, what it verified, what it skipped and where it
  was unsure, so the human can actually take the decision.

## Rationale

- Responsibility requires someone who can be held to it — legally, organizationally and morally.
- Intent is often implicit; humans hold context (business, users, politics, history) that isn't in the repository.
- Explicit human decision points are where wrong assumptions get caught cheaply
  ([plan → implement → verify](../practices/plan-implement-verify.md)).

## Example

In this repository:

- Every document is written as `draft`; only the maintainer sets it to `adopted`.
- Claude never commits, pushes or stashes — `git commit`, `git push` and `git stash` are denied in
  [.claude/settings.json](../../.claude/settings.json) and by a hook; Claude proposes a commit message, the maintainer commits and is its
  only author (no `Co-Authored-By`, `attribution` empty).
- Reading outside the project is always asked (except the installed skills and the agent's own temp work folder); `auto` and `bypassPermissions` modes are disabled so no classifier
  or bypass takes that decision instead.

## Anti-patterns

- **Rubber-stamping** — approving agent output without reading it; the decision is formally human, actually not.
- **Silent autonomy** — agents that merge, release or send on their own because "it was faster".
- **Hidden uncertainty** — reports that sound confident and omit what wasn't verified.
- **Prompt fatigue** — so many approvals that humans stop looking; gate what matters, automate the rest.

## Related

- [ADR 0001 — Scope and principles](../adr/0001-scope-and-principles.md)
- Practices: [Plan → implement → verify](../practices/plan-implement-verify.md), [Enforce must-hold rules in the harness](../practices/enforce-rules-in-the-harness.md)
- Patterns: [Layered verification gates](../patterns/layered-verification-gates.md), [Writer–reviewer loop](../patterns/writer-reviewer-loop.md)
- Harness: [Permissions](../harness/permissions.md)
