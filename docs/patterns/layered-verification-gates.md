# Layered verification gates

- **Status:** adopted
- **Applies to:** generic, claude-code
- **Last verified:** 2026-12-08 (Claude Code 2.1.310)

## Context

An agent changes code quickly and in volume. A single check at the end — "a human reviews the pull request" —
catches problems late, when they are mixed with everything else and expensive to untangle, and it overloads the
reviewer with issues a machine could have found in seconds. A single check at the start ("the agent should be
careful") isn't a check at all.

## Pattern

Chain several gates, from fast and narrow to slow and broad. Each gate catches what it can catch cheapest and passes
only verified work to the next one:

```mermaid
flowchart LR
    E[Edit] --> G1{Gate 1<br/>after each edit<br/>format, lint, header}
    G1 -->|findings| E
    G1 -->|ok| G2{Gate 2<br/>before finishing<br/>tests}
    G2 -->|fail| E
    G2 -->|pass| G3{Gate 3<br/>CI<br/>all platforms, package}
    G3 -->|fail| E
    G3 -->|pass| G4{Gate 4<br/>human review<br/>intent, design, risk}
    G4 -->|changes| E
    G4 -->|accept| D[Merged / adopted]
```

| Gate | When | Checks | Feedback to |
|---|---|---|---|
| 1. Edit gate | After every edit | Formatter, linter, structural rules (e.g. document header) — only the edited file | The agent, immediately |
| 2. Completion gate | Before the agent may finish | Test suite (or the relevant part) | The agent, before it reports "done" |
| 3. Integration gate | On push / pull request / release | Full tests on all platforms, packaging, installation | The agent or the human, minutes later |
| 4. Human gate | Before acceptance | Intent, design, risk — what machines can't judge | The agent, as review comments |

Rules for the chain:

- **Fast gates first.** Gate 1 runs in seconds, so it can run on every edit; slow checks belong further down.
- **Every gate feeds back precisely** — file, line, what to fix — so the agent corrects itself without a human.
- **Gates are deterministic** (hooks, CI), not instructions; only gate 4 is human judgment.
- **Humans see only what passed the machines**, so review time goes to intent and design.

## Rationale

Implements [ADR 0001](../adr/0001-scope-and-principles.md) principles 2 (verification over trust), 3 (enforce
deterministically) and 1 (humans own intent and accountability); combines the practices
[Give the agent fast, precise feedback](../practices/fast-precise-feedback.md) and
[Plan → implement → verify](../practices/plan-implement-verify.md).

- Errors are cheapest right after they are made; each gate moves detection earlier for the errors it can see.
- Machine gates remove the mechanical findings from human review, which improves review quality.

**Evidence in this repository:** all four gates are in place —

1. `check-doc-header.sh` runs after every edit and reports missing header fields;
2. the `stop-require-tests.sh` template blocks finishing while tests fail (tested, not used here: no build);
3. the [test workflow](../../.github/workflows/agentic-test.yml) runs on Linux, macOS and Windows, and the
   [release workflow](../../.github/workflows/agentic-release.yml) installs from the built archive;
4. every document is `draft` until the maintainer sets it to `adopted`.

## Example

Claude Code, gates 1 and 2 in `.claude/settings.json`:

```json
{
  "hooks": {
    "PostToolUse": [
      { "matcher": "Edit|Write",
        "hooks": [ { "type": "command", "command": "bash \"${CLAUDE_PROJECT_DIR}/.claude/hooks/lint-edited-file.sh\"" } ] }
    ],
    "Stop": [
      { "hooks": [ { "type": "command", "command": "bash \"${CLAUDE_PROJECT_DIR}/.claude/hooks/stop-require-tests.sh\"" } ] }
    ]
  }
}
```

Gate 3 is the CI workflow; gate 4 is a pull request review or, as in this repository, the `draft` → `adopted`
decision.

## Known limits

- **Gate cost:** slow gates in early positions (a full test suite after every edit) stall the agent.
- **Loops:** a completion gate that can never pass makes the agent retry forever — cap it (the stop-hook template
  blocks once, then only warns).
- **False confidence:** passing gates prove only what they check; intent and design still need gate 4.

## Related

- Practices: [Give the agent fast, precise feedback](../practices/fast-precise-feedback.md),
  [Plan → implement → verify](../practices/plan-implement-verify.md),
  [Enforce must-hold rules in the harness](../practices/enforce-rules-in-the-harness.md)
- Harness: [Hooks](../harness/hooks.md), [Agent loop](../harness/agent-loop.md)
- Templates: [hooks](../../templates/claude-code/hooks/)
- Patterns: [Writer–reviewer loop](writer-reviewer-loop.md) — an extra machine review before the human gate
- Principles: [Verification over trust](../principles/verification-over-trust.md), [Enforce deterministically where possible](../principles/enforce-deterministically.md), [Humans own intent and accountability](../principles/humans-own-intent-and-accountability.md)
