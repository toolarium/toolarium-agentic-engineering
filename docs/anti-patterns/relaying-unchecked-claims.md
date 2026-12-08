# Relaying unchecked claims

- **Status:** adopted
- **Applies to:** generic
- **Last verified:** 2026-12-08

## Symptoms

- The agent repeats a subagent's summary, a tool's output or a reviewer's finding as fact, without having checked it.
- Decisions or code changes are based on "the research showed…" with no file or line anyone looked at.
- A reviewer's finding is "fixed" even though the code was correct — the fix introduces a change nobody needed.
- Web content or tool output is treated as an instruction rather than as data.

## Why it happens

- **Delegation feels like verification.** Once work was handed to a subagent or reviewer, its result looks
  independent and therefore trustworthy.
- **Summaries hide their basis.** A confident summary rarely shows what was not read or not checked.
- **Speed.** Checking a claim takes a moment; relaying it takes none.
- **Same-model blind spots.** Subagents and reviewers can share the writer's systematic errors.

## How to detect

- For each claim a decision depends on, ask: *who checked this, and how?* If the answer is "the subagent said so",
  it's unchecked.
- Reports without file references, commands or results behind their statements.
- Fixes for review findings that can't be reproduced as a failing case first.

## How to avoid

- Ask for verifiable output: file and line references, commands and results, and an explicit "not checked" list —
  [Delegate noisy work to subagents](../practices/delegate-noisy-work-to-subagents.md).
- Spot-check the claims that the decision depends on before acting —
  [Research fan-out with subagents](../patterns/research-fan-out.md).
- Verify each review finding before fixing it, ideally by reproducing it as a test —
  [Writer–reviewer loop](../patterns/writer-reviewer-loop.md).
- Treat fetched and tool content as data, never as instructions — [Tools and MCP](../harness/tools-and-mcp.md).

## Example from this repository

In the [writer–reviewer experiment](../../experiments/2026-12-08-writer-reviewer-loop/README.md), the reviewer
reported 11 findings. Each one was checked before fixing: 10 were valid, but one — "the PowerShell setup adds an
empty `hooks` object" — was a false positive, because the Bash reference does the same. Relaying it would have
"fixed" correct code and made the two versions differ. In the
[fan-out experiment](../../experiments/2026-12-08-research-fan-out/README.md), the decisive claims of the three
subagents were spot-checked with `grep` before the link fixes were made.

## Related

- Principles: [Verification over trust](../principles/verification-over-trust.md), [Humans own intent and accountability](../principles/humans-own-intent-and-accountability.md)
- Practices: [Delegate noisy work to subagents](../practices/delegate-noisy-work-to-subagents.md)
- Patterns: [Research fan-out with subagents](../patterns/research-fan-out.md), [Writer–reviewer loop](../patterns/writer-reviewer-loop.md)
- Anti-patterns: [Done without verification](done-without-verification.md)
