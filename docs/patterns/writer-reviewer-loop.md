# Writer–reviewer loop

- **Status:** adopted
- **Applies to:** generic, claude-code
- **Last verified:** 2026-12-08 (Claude Code 2.1.310)

## Context

An agent reviewing its own work is a weak check: it shares the assumptions it made while writing, remembers what it
*meant* rather than reading what it *wrote*, and tends to confirm itself. Human review catches this, but humans
should spend their time on intent and design — not on the bugs, gaps and inconsistencies an independent machine
reviewer could have found first.

## Pattern

Separate writing from reviewing: a **writer** produces the change, an independent **reviewer** — a fresh agent
without the writer's context — checks it against the requirement and returns findings. The writer fixes them; the
loop repeats until the reviewer has no relevant findings or a round limit is reached. Only then does the human review.

```mermaid
flowchart LR
    R[Requirement<br/>+ plan] --> W[Writer<br/>implements]
    W --> V[Reviewer<br/>fresh context, read-only]
    V -->|findings| W
    V -->|no relevant findings<br/>or round limit| H[Human review]
```

1. **Same yardstick** — writer and reviewer get the same requirement and acceptance criteria.
2. **Independent reviewer** — a new agent (subagent) that sees the requirement and the change, not the writer's
   conversation; read-only, so it can't "fix" things itself.
3. **Structured findings** — each finding has a location, the problem, why it matters and a severity; the reviewer
   also states what it checked.
4. **Bounded loop** — at most N rounds (e.g. 2–3); open findings after the limit go to the human, not into another
   round.
5. **Human last** — the human sees the change plus the remaining findings and decides.

## Rationale

Implements [ADR 0001](../adr/0001-scope-and-principles.md) principle 2 (verification over trust) and supports
principles 1 (humans own the decision), 4 (context is a scarce resource — the review runs in its own context) and
5 (least privilege — a read-only reviewer); builds on
[Delegate noisy work to subagents](../practices/delegate-noisy-work-to-subagents.md) and fits as an extra gate
before the human in [Layered verification gates](layered-verification-gates.md).

- A reviewer without the writer's context reads what is actually there, not what was intended.
- Structured findings with severity keep the loop focused and make the remaining risk visible to the human.
- A round limit prevents endless back-and-forth over matters of taste.

**Evidence in this repository:** the [writer–reviewer experiment](../../experiments/2026-12-08-writer-reviewer-loop/README.md)
reviewed the Windows setup script in two rounds. Round 1: 11 findings, 10 valid (7 fixed, 3 accepted and
documented, 1 false positive); round 2: all fixes verified, 4 new valid findings — including a bug in the reference
Bash script itself. The writer's own passing tests had missed all of them; tests grew from 26 to 36 checks.
Verifying each finding before fixing was essential (one false positive).

## Example

Reviewer brief (generic):

```text
Review the change below against the requirement. Read-only, no edits.
Requirement: <requirement and acceptance criteria>
Change: <diff or list of files>
Return: findings as | file:line | problem | why it matters | severity (blocker/major/minor) |,
then "checked:" what you verified and "not checked:" what you could not.
Only report problems; no style preferences unless they violate a stated convention.
```

**In Claude Code:**

- A read-only reviewer subagent (`tools: Read, Glob, Grep`) in `.claude/agents/reviewer.md`
  or `~/.claude/agents/reviewer.md` ([reviewer](../../user-setup/agents/reviewer.md), installed for all projects by
  the toolarium setup), called with the brief above after each implementation step.
- The built-in `/code-review` skill reviews the current diff at a chosen effort level, optionally applying the fixes
  (`--fix`); use it as the reviewer step when the requirement is clear from the change itself.

## Known limits

- **Shared blind spots** — writer and reviewer may run on the same model and share its systematic errors; the human
  review stays necessary.
- **Nitpicking** — without severity and a "no style preferences" rule, the loop spends rounds on taste.
- **Cost** — every round is another full review; bound the rounds and the scope.
- **Missing requirement** — a reviewer without the requirement can only check form, not whether the right thing
  was built.

## Related

- Practices: [Delegate noisy work to subagents](../practices/delegate-noisy-work-to-subagents.md),
  [Plan → implement → verify](../practices/plan-implement-verify.md)
- Patterns: [Layered verification gates](layered-verification-gates.md), [Research fan-out with subagents](research-fan-out.md)
- Harness: [Subagents](../harness/subagents.md)
- Principles: [Verification over trust](../principles/verification-over-trust.md), [Humans own intent and accountability](../principles/humans-own-intent-and-accountability.md), [Context is a scarce resource](../principles/context-is-a-scarce-resource.md), [Least privilege and reversibility](../principles/least-privilege-and-reversibility.md)
