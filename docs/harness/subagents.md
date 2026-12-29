# Subagents

- **Status:** adopted
- **Applies to:** generic (with Claude Code mapping)
- **Last verified:** 2026-12-08 (Claude Code 2.1.310)

## Definition

A **subagent** is an agent started by another agent to handle a subtask. It runs its own loop in its **own context
window**, usually with its own instructions, tool set and permissions, and returns only a result — typically a
summary — to the agent that started it.

Subagents are the harness's main mechanism for **context isolation** and **delegation**: the main agent stays
focused on decisions while subagents absorb the noise of searching, reading and trying.

## Why delegate

| Reason | Effect |
|---|---|
| **Context isolation** | Large reads, searches and dead ends stay out of the main context; only the result comes back |
| **Specialization** | A focused system prompt for one job (review, research, test analysis) performs better than a generalist |
| **Least privilege** | A subagent gets only the tools it needs — e.g. a reviewer that can read but not edit |
| **Parallelism** | Independent subtasks run concurrently |
| **Cost / model routing** | Simple tasks run on a smaller, faster model |
| **Independent judgment** | A reviewer without the author's context sees the work with fresh eyes |

## When not to delegate

- **Tasks needing back-and-forth** with the human or tight coupling to the ongoing conversation.
- **Small tasks** where writing the brief costs more than doing the work.
- **Tightly interdependent edits** — parallel agents editing the same files conflict; serialize or isolate them.

## Design guidelines

- **Write a self-contained brief.** A subagent does not see the conversation. State goal, relevant context, scope
  boundaries, and the expected output format explicitly.
- **Define the return format.** Ask for what the main agent needs to decide: findings, file references,
  a verdict — not a narrative of everything tried.
- **Constrain tools by role.** Researchers and reviewers read; only implementers write.
- **Verify, don't relay.** A subagent's summary can be incomplete or wrong. Check claims that matter before acting
  on them or passing them to the human ([ADR 0001, principle 2](../adr/0001-scope-and-principles.md)).
- **Isolate parallel writers.** Give each writing subagent its own workspace (e.g. a git worktree) and merge
  deliberately.
- **Keep descriptions short and specific.** The description decides when a subagent is chosen and is loaded into
  the main context; detail belongs in the subagent's own prompt.
- **Watch the total cost.** Each subagent consumes its own tokens; many subagents returning long reports also fill
  the main context.

## Common shapes

| Shape | Description |
|---|---|
| **Researcher** | Read-only exploration; returns a condensed answer with file references |
| **Reviewer** | Independent review of a change with restricted tools; returns findings ([reviewer](../../user-setup/agents/reviewer.md), installed by the toolarium setup) |
| **Fixer** | Writes tests and fixes from a brief without a shell; the main agent builds and verifies ([fixer](../../user-setup/agents/fixer.md), installed by the toolarium setup) |
| **Fan-out** | One task split into independent parts handled in parallel; results merged by the main agent |
| **Orchestrator–worker** | Main agent plans and delegates implementation units, then integrates and verifies |

Detailed workflows built from these shapes belong in [patterns](../patterns/).

## Anti-patterns

- **Delegation without a brief** — "look into this" leaves the subagent guessing because it lacks the conversation.
- **Blind trust in summaries** — acting on a subagent's claim without checking it.
- **Parallel agents on the same files** — conflicting edits and lost work.
- **Subagents for everything** — overhead and cost without benefit for small, conversational tasks.
- **All tools for every subagent** — loses the least-privilege benefit.

## Mapping to Claude Code

### Built-in subagents

| Subagent | Purpose | Tools |
|---|---|---|
| `Explore` | File discovery, code search | Read-only (no Edit/Write) |
| `Plan` | Research for plan mode | Read-only (no Edit/Write) |
| `general-purpose` | Complex multi-step tasks, code changes | All subagent tools |

Plus helper agents such as `claude-code-guide` and `statusline-setup`.

### Custom subagents

Markdown files with YAML frontmatter; the body is the system prompt.

```markdown
---
name: doc-reviewer
description: Reviews documentation changes against the repo's templates and principles. Use proactively after editing docs/.
tools: Read, Glob, Grep
model: sonnet
---

You review Markdown documentation. Check the header, the template sections and the links.
Return a list of findings with file and line; no rewrites.
```

| Location | Scope | Priority |
|---|---|---|
| Managed settings | Organization | 1 (highest) |
| `--agents` CLI flag (JSON) | Current session | 2 |
| `.claude/agents/` | Project (commit it) | 3 |
| `~/.claude/agents/` | All your projects | 4 |
| Plugin `agents/` | Where the plugin is enabled | 5 |

Key frontmatter fields (only `name` and `description` are required):

| Field | Purpose |
|---|---|
| `tools` / `disallowedTools` | Allow-list / deny-list of tools; inherits all if `tools` is omitted |
| `model` | `sonnet`, `opus`, `haiku`, `fable`, full model ID, or `inherit` |
| `permissionMode` | e.g. `plan`, `acceptEdits`, `dontAsk` for this subagent |
| `maxTurns` | Turn budget; output is marked partial when exhausted |
| `skills` | Skills preloaded into the subagent's context |
| `mcpServers`, `hooks` | MCP servers and hooks scoped to this subagent |
| `memory` | Persistent memory: `user`, `project` (recommended) or `local` |
| `isolation: worktree` | Runs in a temporary git worktree |
| `background` | Always run in the background |
| `omitClaudeMd` | Start without CLAUDE.md files |

Unknown fields are ignored silently — check spelling (camelCase).

### Behavior

- **Delegation:** automatic, based on the request and the `description` (phrases like "use proactively"
  encourage it), or explicit ("use the doc-reviewer subagent …", `@"doc-reviewer (agent)"`, `claude --agent`).
- **Context:** a subagent does not see the conversation history or files already read. It starts with its system
  prompt, the delegation message, CLAUDE.md files, a git status snapshot and preloaded skills.
- **Return:** a summary arrives in the main conversation; background subagents report via a notification.
- **Foreground / background:** foreground blocks the main conversation; background runs concurrently, permission
  prompts surface in the main session.
- **Nesting:** subagents can spawn subagents up to 3 levels deep by default
  (`CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH`; `1` disables nesting).
- **Budget:** subagent descriptions above 15,000 tokens in total trigger a startup warning; subagent usage counts
  toward the same usage limits as the main conversation.
- **Related features:** agent teams (coordinated sessions), background agents and cross-session messaging cover
  multi-session work beyond a single conversation.

Source: <https://code.claude.com/docs/en/sub-agents>.
