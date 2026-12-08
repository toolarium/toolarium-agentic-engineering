# Research fan-out with subagents

- **Status:** adopted
- **Applies to:** generic, claude-code
- **Last verified:** 2026-12-08 (Claude Code 2.1.310)

## Context

Some questions require reading a lot before a decision can be made: "where is X used across the codebase?",
"how do these five services handle authentication?", "what do the docs say about A, B and C?". Done sequentially in
the main session, the reading takes long and fills the main context with material that is no longer needed once the
answer is known.

## Pattern

Split the question into independent parts, research each part in its own subagent in parallel, and merge the
condensed results in the main session:

```mermaid
flowchart LR
    Q[Question] --> S[Split into<br/>independent parts]
    S --> A1[Subagent 1<br/>read-only]
    S --> A2[Subagent 2<br/>read-only]
    S --> A3[Subagent 3<br/>read-only]
    A1 -->|summary| M[Merge and<br/>check in main session]
    A2 -->|summary| M
    A3 -->|summary| M
    M --> D[Decision / plan]
```

1. **Split** — parts must be independent (different modules, sources or questions) so no subagent needs another's
   result.
2. **Brief** — each subagent gets a self-contained brief: goal, scope, the exact return format, no code changes.
3. **Research in parallel** — read-only subagents; only their summaries come back.
4. **Merge and check** — the main session combines the results, resolves contradictions, and spot-checks the claims
   that the decision depends on.

## Rationale

Implements [ADR 0001](../adr/0001-scope-and-principles.md) principle 4 (context is a scarce resource) and supports
principles 2 (verification over trust) and 5 (least privilege — read-only researchers); builds on the practice
[Delegate noisy work to subagents](../practices/delegate-noisy-work-to-subagents.md).

- Parallel subagents shorten wall-clock time for independent reading.
- Each subagent's reading stays in its own context; the main session receives only summaries.
- A uniform return format makes merging straightforward and contradictions visible.

**Evidence in this repository:** the [fan-out experiment](../../experiments/2026-12-08-research-fan-out/README.md)
split a link-consistency question into three parts for three parallel read-only subagents: 23.5 s wall-clock instead
of 61.4 s sequential (2.6× faster), ~83,100 tokens consumed in the subagents, ~1,400 returned (≈ 1 : 60), all
spot-checked claims correct. The [single-subagent experiment](../../experiments/2026-12-08-research-subagent-context/README.md)
showed the same context saving for one task (~25,900 consumed, ~750 returned). Note: fan-out saves time and main
context, not tokens — the total cost is the sum of all subagents.

## Example

Question: "How is retry handled across our three clients?" — one brief per client, identical return format:

```text
Scope: src/payment/ only. Read-only, no code changes.
Question: where and how are calls retried (attempts, backoff, which errors)?
Return: a table | file:line | what is retried | attempts | backoff | errors retried |, then open uncertainties.
```

The same brief with `src/shipping/` and `src/notification/` goes to two more subagents; the main session merges
the three tables and checks the rows that differ.

In Claude Code: ask for the parts "in parallel, each with a read-only subagent", or use the built-in `Explore`
agent or a custom read-only `researcher` ([template](../../templates/claude-code/agents/researcher.md)).
Background subagents run concurrently; their results arrive as notifications.

## Known limits

- **Dependent parts** don't fan out — if part B needs part A's answer, run them in sequence.
- **Total cost** grows with the number of subagents, even though the main context stays small.
- **Merging effort:** inconsistent return formats or overlapping scopes produce contradictions to resolve.
- **Wrong summaries** — each summary is a claim; check what the decision depends on.
- **Not for small questions** — writing several briefs costs more than reading two files.

## Related

- Practice: [Delegate noisy work to subagents](../practices/delegate-noisy-work-to-subagents.md)
- Harness: [Subagents](../harness/subagents.md), [Context and memory](../harness/context-and-memory.md)
- Experiment: [Research subagent context](../../experiments/2026-12-08-research-subagent-context/README.md)
- Principles: [Context is a scarce resource](../principles/context-is-a-scarce-resource.md), [Verification over trust](../principles/verification-over-trust.md), [Least privilege and reversibility](../principles/least-privilege-and-reversibility.md)
