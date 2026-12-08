# Harness

- **Status:** adopted
- **Applies to:** generic (with Claude Code mapping)
- **Last verified:** 2026-12-08 (Claude Code 2.1.310)

## What a harness is

A model on its own only turns text into text. It becomes an **agent** when something runs it in a loop, gives it
tools, executes those tools, and feeds the results back. That "something" is the **harness**: everything around
the model that turns it into a working agent and keeps it within bounds.

> **Agent = model + harness.** The model brings reasoning; the harness determines what the agent can see, what it
> can do, what it is allowed to do, and when it stops.

The harness is where engineering effort pays off most: the same model behaves very differently depending on
its tools, context and guardrails. It is also the place to enforce rules deterministically
([ADR 0001, principle 3](../adr/0001-scope-and-principles.md)).

## Building blocks

```mermaid
flowchart LR
    U[Human / trigger] -->|goal| L
    subgraph H[Harness]
        L[Agent loop] --> C[Context assembly]
        C --> M((Model))
        M -->|tool call| P{Permissions}
        P -->|allowed| K[Hooks]
        K --> T[Tools / MCP]
        T --> S[Sandbox]
        T -->|result| L
        L <--> Mem[(Memory)]
        L --> Sub[Subagents]
    end
    L -->|done| V[Verification / human review]
```

| Building block | Question it answers | Document |
|---|---|---|
| Agent loop | How does the agent work step by step, and when does it stop? | [agent-loop.md](agent-loop.md) |
| Context & memory | What does the model see, and what persists across sessions? | [context-and-memory.md](context-and-memory.md) |
| Tools & MCP | What can the agent do? | [tools-and-mcp.md](tools-and-mcp.md) |
| Permissions | What is the agent allowed to do without asking? | [permissions.md](permissions.md) |
| Sandbox | What can it physically reach, even if permissions fail? | covered in [permissions.md](permissions.md#sandboxing) |
| Hooks | Which deterministic checks and actions run at fixed points? | [hooks.md](hooks.md) |
| Subagents | How is work delegated and context isolated? | [subagents.md](subagents.md) |
| Skills | How is task-specific know-how loaded on demand? | [skills.md](skills.md) |

## Design guidelines

- **Layer the guardrails.** Instructions (CLAUDE.md) guide; permissions decide; hooks enforce custom rules;
  the sandbox limits the blast radius. No single layer is sufficient — instructions can be ignored, rules can
  have gaps, a sandbox does not judge intent.
- **Push must-hold rules down the stack.** The more critical a rule, the more deterministic its enforcement
  should be: instruction → permission rule → hook → sandbox / CI.
- **Version the harness like code.** Project-level configuration is committed and reviewed; personal
  preferences stay in local, git-ignored files.
- **Design for the unattended case.** A harness that only works with a human approving every step does not
  scale to automation; define what runs without prompts and what is denied outright.

## Mapping to Claude Code

| Building block | Claude Code |
|---|---|
| Agent loop | The Claude Code CLI / IDE / desktop app; Claude Agent SDK for custom harnesses |
| Context & memory | `CLAUDE.md` files, `.claude/rules/`, auto memory, compaction |
| Tools & MCP | Built-in tools (Read, Edit, Bash, …), MCP servers |
| Permissions | Permission modes + `permissions` allow/ask/deny rules in `settings.json` |
| Sandbox | OS-level sandbox for shell commands (filesystem and network isolation) |
| Hooks | `hooks` in `settings.json`, plugins, skill/subagent frontmatter |
| Subagents | Agent tool, `.claude/agents/*.md` |
| Skills | `.claude/skills/`, plugins |

Settings live in several scopes: managed policy (organization), user (`~/.claude/settings.json`),
project (`.claude/settings.json`, committed) and local (`.claude/settings.local.json`, personal).
Source: <https://code.claude.com/docs/en/settings>.
