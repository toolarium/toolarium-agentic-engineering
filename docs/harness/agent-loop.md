# Agent loop

- **Status:** adopted
- **Applies to:** generic (with Claude Code mapping)
- **Last verified:** 2026-12-08 (Claude Code 2.1.310)

## Definition

The agent loop is the core cycle of every harness: the model decides on the next step, the harness executes it,
and the result becomes input for the next decision — until the goal is reached or the loop is stopped.

```mermaid
flowchart TD
    G[Goal / prompt] --> A[Assemble context]
    A --> M((Model call))
    M -->|tool calls| P{Permission check}
    P -->|denied| R[Result: denial reason]
    P -->|allowed| X[Execute tool]
    X --> R2[Tool result]
    R --> A
    R2 --> A
    M -->|final answer, no tool calls| S{Stop conditions}
    S -->|blocked, e.g. by Stop hook| A
    S -->|accepted| D[Done → verification]
```

## Phases

1. **Assemble context** — system prompt, instruction files, conversation so far, tool results. When the window
   fills up, older content is summarized (compaction), which loses detail.
2. **Model call** — the model either answers or requests one or more tool calls (possibly in parallel).
3. **Permission check** — the harness decides per call: allow, ask a human, or deny.
4. **Execute** — the tool runs, ideally inside a sandbox; hooks may run before and after.
5. **Feed back** — the result (or the denial reason) goes back into the context. Errors are information, not the
   end of the loop: a good agent reacts to a failed test or a denied command.
6. **Stop** — the model ends its turn without tool calls. The harness may accept this or push back (e.g. a hook
   that blocks stopping while tests are still failing).

## Properties that matter

- **Stop conditions are explicit.** "The model said it is done" is the weakest stop condition. Stronger ones:
  tests pass, build is green, a checklist is complete, a turn or cost budget is exhausted.
- **Every iteration costs context.** Long loops degrade through accumulated tool output; noisy tools (huge logs,
  full file dumps) shorten the useful life of a session. Delegating to subagents keeps the main loop's context
  clean.
- **The loop needs feedback signals.** An agent can only self-correct when it observes results: compiler errors,
  test output, linter findings. Provide fast, precise, machine-readable feedback.
- **Interactive vs. unattended.** Interactively, a human can approve and redirect. Unattended (CI, scheduled
  agents), every prompt that would wait for a human must be pre-decided — allowed or denied — or the run stalls.
  Note: the global install (see [permissions](permissions.md)) disables `auto` mode to enforce the rule that reads
  outside the project always require explicit approval. Unattended runs must therefore pre-configure their allowed
  actions via `allow` rules or `acceptEdits` mode rather than relying on `auto`'s classifier.

## Anti-patterns

- **Open-ended loops** without budget or verifiable stop condition — the agent "finishes" with unverified work or
  runs until the context is exhausted.
- **Silent failures** — tools that swallow errors deprive the loop of the signal it needs to self-correct.
- **One giant session** for unrelated tasks — context pollution; start fresh sessions per task.

## Mapping to Claude Code

| Concept | Claude Code |
|---|---|
| Loop implementation | Claude Code CLI / IDE / desktop app; Claude Agent SDK for building your own |
| Unattended runs | `claude -p "<prompt>"` (print / headless mode), Agent SDK, scheduled routines |
| Compaction | Automatic when the context fills; `/compact` manually; `PreCompact` / `PostCompact` hooks |
| Stop control | `Stop` / `SubagentStop` hooks can block stopping with `decision: "block"` and a reason |
| Fresh context | `/clear`, new session, or delegation to a subagent |

Source: <https://code.claude.com/docs/en/hooks>.
