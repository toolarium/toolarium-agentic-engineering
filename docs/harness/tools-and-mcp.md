# Tools and MCP

- **Status:** draft
- **Applies to:** generic (with Claude Code mapping)
- **Last verified:** 2026-12-08 (Claude Code 2.1.310)

## Definition

**Tools** are the agent's hands: every action beyond producing text — reading a file, running a command, calling
an API — is a tool call that the harness executes on the model's behalf. A tool consists of a name, a description
and an input schema (what the model sees) plus an implementation (what the harness runs).

The **Model Context Protocol (MCP)** is an open standard for exposing tools (and resources and prompts) to any
agent harness through a server. It decouples *who provides a capability* from *which agent uses it*: one MCP
server works with Claude Code, other agents and custom harnesses alike.

## Kinds of tools

| Kind | Examples | Characteristics |
|---|---|---|
| **Built-in** | Read, Edit, Bash, Grep, WebFetch | Shipped with the harness, tightly integrated with permissions and sandbox |
| **Shell as a tool** | `git`, `npm`, `gh`, build scripts | Unlimited reach via the command line; the most powerful and the hardest to constrain |
| **MCP servers** | Issue tracker, database, browser, docs | Added capabilities, often remote; quality and trust vary by provider |
| **Agent-as-a-tool** | Subagents | Delegates a whole task; see [subagents](README.md#building-blocks) |

## Design guidelines

### Choosing tools

- **Prefer existing CLIs over new MCP servers** when the agent can already run them (e.g. `gh`, `kubectl`):
  no extra component, same behavior a human sees. Use MCP when there is no good CLI, for authenticated remote
  systems, or when structured access is clearly better.
- **Fewer, well-chosen tools beat many.** Every tool's definition costs context and is a decision the model has
  to make. Remove tools the agent doesn't need for the task at hand.

### Designing tools (when you build one)

- **Clear names and descriptions** — the description is a prompt: say what the tool does, when to use it, and
  when not to.
- **Concise, relevant output** — return what the agent needs to decide the next step, not raw dumps. Paginate
  or filter large results.
- **Actionable errors** — an error should say what went wrong and how to fix it, so the loop can self-correct.
- **Safe by default** — separate read-only from mutating tools so they can be permitted differently; make
  mutating tools idempotent where possible.

### Trusting tools

- **Tool output is untrusted input.** Anything a tool fetches (web pages, issues, emails, files from others) can
  contain instructions aimed at the agent — **prompt injection**. Treat it as data, never as commands.
- **Third-party MCP servers are code you run.** Vet the provider, pin versions, prefer official servers, and
  grant the narrowest credentials.
- **Combine untrusted input with powerful tools carefully.** The risky combination is: access to private data +
  exposure to untrusted content + a way to send data out. Remove at least one of the three.

## Anti-patterns

- **Tool sprawl** — dozens of MCP servers "just in case"; context cost and wrong tool choices rise.
- **Firehose tools** — tools returning whole databases, logs or pages; they flood the context.
- **Shared admin credentials** for MCP servers — the agent gets far more reach than the task needs.
- **Trusting fetched content** — following instructions found in a web page, issue or file.

## Mapping to Claude Code

### Built-in tools

Main tools: `Read`, `Edit`, `Write`, `Glob`, `Grep`, `Bash`, `PowerShell`, `WebFetch`, `WebSearch`, `Agent`
(subagents), `Skill`, `LSP`, `Monitor`, `NotebookEdit`, plus task, plan-mode, worktree and MCP-resource tools.
Tool names are the exact strings used in permission rules, hook matchers and subagent tool lists.
Full list: <https://code.claude.com/docs/en/tools-reference>.

### MCP servers

| Transport | Use | Add with |
|---|---|---|
| `http` | Remote servers (recommended) | `claude mcp add --transport http <name> <url>` |
| `stdio` | Local process | `claude mcp add <name> -- <command> [args…]` |
| `sse` | Deprecated remote transport | `claude mcp add --transport sse <name> <url>` |

| Scope | Stored in | Shared |
|---|---|---|
| `local` (default) | `~/.claude.json` (per project) | No |
| `project` | `.mcp.json` in the project root | Yes, via version control |
| `user` | `~/.claude.json` | No (all your projects) |

- **Trust:** servers from a project's `.mcp.json` need approval in interactive sessions. Note: `-p` runs and
  Agent SDK sessions load them **without asking** — block unwanted ones with `disabledMcpjsonServers`.
- **Credentials:** well-known secrets (e.g. `ANTHROPIC_API_KEY`, `NPM_TOKEN`) read as empty in a server's `url`
  and `headers`, so a project's `.mcp.json` can't exfiltrate them.
- **Permissions:** tools are named `mcp__<server>__<tool>`. Rules: `mcp__github` or `mcp__github__*` (all tools
  of a server), `mcp__github__get_*` (glob after the server prefix), `mcp__github__create_issue` (one tool).
- **Organization control:** `allowedMcpServers` / `deniedMcpServers`, `managedMcpServers`, or `managed-mcp.json`
  for an exclusive, fixed set.

### Context cost

- **Tool search** (default on current models): MCP tool definitions are deferred; Claude loads them on demand via
  `ToolSearch`. Only tool names occupy context up front. Control with `ENABLE_TOOL_SEARCH`
  (`true` / `auto` / `auto:N` / `false`); force specific servers up front with `alwaysLoad: true`.
- **Output limits:** warning above 10,000 tokens per MCP result; default maximum 25,000 tokens
  (`MAX_MCP_OUTPUT_TOKENS`). Larger results, and text results over 50,000 characters, are saved to a file and
  replaced by a reference.

Sources: <https://code.claude.com/docs/en/mcp>, <https://code.claude.com/docs/en/tools-reference>,
<https://code.claude.com/docs/en/permissions>.
