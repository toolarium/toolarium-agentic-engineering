# Hooks

- **Status:** adopted
- **Applies to:** generic (with Claude Code mapping)
- **Last verified:** 2026-12-08 (Claude Code 2.1.310)

## Definition

Hooks are **deterministic code the harness runs at defined points in the agent lifecycle** — before or after a
tool call, when a prompt is submitted, when the agent wants to stop, and so on. Unlike instructions, which the
model may or may not follow, a hook *always* runs.

Hooks are the main tool for [ADR 0001, principle 3](../adr/0001-scope-and-principles.md): rules that must always
hold belong in the harness, not only in prose.

## What hooks are good for

| Purpose | Lifecycle point | Example |
|---|---|---|
| **Block** unsafe actions | before tool use | Refuse `rm -rf`, writes to generated files, edits on `main` |
| **Enforce quality** | after tool use | Run formatter/linter on every edited file; feed errors back |
| **Gate completion** | on stop | Prevent "done" while tests fail or a checklist is incomplete |
| **Inject context** | session start, prompt submit | Add current branch, open issues or date to the context |
| **Observe / audit** | any | Log tool calls, notify on long runs, collect metrics for evals |

## Design guidelines

- **Fast and deterministic.** Hooks run on every matching event; slow hooks slow down every step.
- **Fail with a reason.** A blocking hook must tell the agent *why* and *what to do instead*, so the loop can
  self-correct.
- **Narrow matchers.** Match the specific tool/command; avoid hooks that inspect every event.
- **Hooks are code — review them.** A project hook runs with the user's permissions on every contributor's
  machine. Treat it like any other executable in the repository.
- **Cross-platform.** Prefer Python/Node scripts, or provide both shell variants (see [CLAUDE.md](../../CLAUDE.md)).

## Mapping to Claude Code

### Configuration

Hooks live in `settings.json` (user, project, local, managed), plugins (`hooks/hooks.json`) or skill/subagent
frontmatter. Three levels: event → matcher group → handler.

```json
{
  "hooks": {
    "PreToolUse": [
      {
        "matcher": "Bash",
        "hooks": [
          { "type": "command", "if": "Bash(rm *)", "command": "${CLAUDE_PROJECT_DIR}/.claude/hooks/block-rm.py" }
        ]
      }
    ]
  }
}
```

- **Matcher:** exact tool name, a list (`Edit|Write`), or a regex (`mcp__memory__.*`); empty or `*` matches all.
- **Handler types:** `command` (shell), `http` (POST to URL), `mcp_tool`, `prompt` (single-turn model check),
  `agent` (experimental; subagent with read tools).

### Most important events

| Event | Fires | Can block |
|---|---|---|
| `SessionStart` | Session begins or resumes | no (can add context) |
| `UserPromptSubmit` | Before a prompt is processed | yes |
| `PreToolUse` | Before a tool call | yes |
| `PermissionRequest` | A tool call needs a permission decision | yes (allow/deny) |
| `PostToolUse` | After a successful tool call | no undo; `block` feeds reason back to Claude |
| `Stop` / `SubagentStop` | Agent / subagent wants to finish | yes (forces continuation) |
| `PreCompact` / `PostCompact` | Around context compaction | `PreCompact` yes |
| `SessionEnd` | Session terminates | no |

The full list (30+ events, incl. worktree, task, config and MCP elicitation events) is in the reference.

### Exit codes and output (command hooks)

- **0** — success; stdout parsed as JSON if it is a single JSON object. No output = no decision.
- **2** — blocking error on events that can block; stderr is the reason shown to Claude.
- **other** — non-blocking error; the action proceeds (unless `"onFailure": "block"`). Use `exit 2` to enforce.

`PreToolUse` JSON decision:

```json
{
  "hookSpecificOutput": {
    "hookEventName": "PreToolUse",
    "permissionDecision": "deny",
    "permissionDecisionReason": "Destructive command blocked by hook"
  }
}
```

`permissionDecision` values: `allow`, `deny`, `ask`, `defer`. Note: a hook's `allow` does **not** override
deny/ask permission rules. Other events use top-level `{"decision": "block", "reason": "…"}`;
`hookSpecificOutput.additionalContext` injects text into Claude's context.

Source: <https://code.claude.com/docs/en/hooks>.

## Anti-patterns

- **Exit 1 for enforcement** — non-blocking; the action still runs.
- **Hooks as the only security layer** — they match on tool input; combine with permissions and the sandbox.
- **Silent blocking** — blocks without a reason leave the agent guessing and retrying.
- **Heavy work in `PreToolUse`** — e.g. a full test suite before every edit; move it to `PostToolUse` or `Stop`.
