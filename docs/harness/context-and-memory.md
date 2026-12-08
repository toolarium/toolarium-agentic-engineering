# Context and memory

- **Status:** adopted
- **Applies to:** generic (with Claude Code mapping)
- **Last verified:** 2026-12-08 (Claude Code 2.1.310)

## Definition

The **context window** is everything the model sees in a single call: system prompt, instructions, conversation,
file contents, tool results. The model knows nothing outside it. **Memory** is what carries knowledge *across*
context windows and sessions — written down somewhere and loaded back in.

**Context engineering** is deciding deliberately what enters the context, when, in what form, and what leaves
it. It is the single biggest lever on agent quality after the model itself
([ADR 0001, principle 4](../adr/0001-scope-and-principles.md)).

## Why context is scarce

- **Finite size.** Large windows exist, but every token in them costs money and latency on every call.
- **Attention dilutes.** The more irrelevant content is in context, the less reliably the model follows the parts
  that matter. Long instruction files reduce adherence; contradictory instructions get resolved arbitrarily.
- **It degrades over a session.** Tool output, file dumps and dead ends accumulate. When the window fills up, the
  harness summarizes (compaction), and detail is lost.

## Layers of context

| Layer | Lifetime | Loaded | Examples |
|---|---|---|---|
| **Always-on instructions** | Persistent | Every session, at start | Project instruction file, organization policy |
| **Scoped instructions** | Persistent | On demand, when relevant files are touched | Rules for `api/**`, subdirectory instruction files |
| **On-demand knowledge** | Persistent | When the task needs it | Skills, docs, referenced files |
| **Memory** | Persistent, agent-written | Index at start, details on demand | Learned preferences, corrections, project facts |
| **Working context** | One session | Accumulates during work | Conversation, file reads, tool results |
| **Isolated context** | One subtask | In a separate window | Subagent research; only a summary returns |

The rule of thumb: **the more often something is loaded, the shorter it must be.** Push everything that is not
needed in every session down the table.

## Design guidelines

- **Keep always-on instructions short and current.** State what the agent cannot derive from the code: purpose,
  conventions, commands, boundaries. Do not restate what the repository already shows.
- **Scope instructions to where they apply.** Instructions for one part of the codebase load only when the agent
  works there.
- **Load knowledge on demand.** Reference docs instead of inlining them; package procedures as skills.
- **Isolate noisy work.** Delegate broad searches and large reads to subagents; keep the main context for
  decisions.
- **One task per session.** Clear or start fresh when switching to unrelated work.
- **Make tool output concise.** Tools that print only what is relevant (failing tests, not the full log) keep
  sessions usable longer.
- **Treat memory as data, not truth.** Memory reflects what was true when written; verify facts (file names,
  flags) before acting on them, and prune memory that turned out wrong.
- **Don't store in memory what the repo records.** Code structure, history and decisions belong in the
  repository (code, git, ADRs), where they are reviewed and versioned.

## Anti-patterns

- **The [overloaded instruction file](../anti-patterns/overloaded-instruction-file.md)** — hundreds of lines covering everything; adherence drops and nobody
  maintains it.
- **Contradictory instructions** across files — the agent picks one arbitrarily.
- **Imports as a size fix** — splitting a file with imports organizes it but does not reduce what is loaded.
- **Context hoarding** — one endless session across many tasks; quality decays and compaction drops what
  mattered.
- **Critical rules only in scoped or conversation context** — they can be summarized away during compaction.

## Mapping to Claude Code

### What loads at session start

System prompt, CLAUDE.md files, the auto memory index, MCP tool names and skill descriptions. Run `/context`
for a live breakdown of what occupies the window; `/memory` to open the loaded instruction and memory files.

### Instruction files

| Scope | Location | Shared via |
|---|---|---|
| Managed policy | OS-specific system path (e.g. `C:\Program Files\ClaudeCode\CLAUDE.md`) or `claudeMd` in managed settings | IT / MDM |
| User | `~/.claude/CLAUDE.md` | — (personal, all projects) |
| Project | `./CLAUDE.md` or `./.claude/CLAUDE.md` | Version control |
| Local | `./CLAUDE.local.md` (git-ignore it) | — (personal, this project) |

- Files in the working directory **and every directory above it** load at launch and are **concatenated**, not
  overridden — ordered from filesystem root down, so closer files are read last.
- Files in **subdirectories** load on demand, when Claude works with files there.
- **Imports:** `@path/to/file` expands the file into context (relative to the importing file, max depth 4).
  Imports organize, but don't reduce context cost. Imports outside the project require a one-time approval.
- **Size:** target **under 200 lines** per CLAUDE.md; longer files reduce adherence.
- **AGENTS.md:** read in place of CLAUDE.md when no CLAUDE.md / CLAUDE.local.md exists in the working directory or
  above (v2.1.277+). To serve both, keep one `AGENTS.md` and import it from `CLAUDE.md`.

### Rules (`.claude/rules/`)

Topic-specific Markdown files, discovered recursively. Without frontmatter they load like CLAUDE.md. With
`paths:` frontmatter (globs) they load only when Claude reads or edits matching files.

### Auto memory

- Notes Claude writes itself (preferences, corrections, project facts not derivable from code).
- Stored per repository at `~/.claude/projects/<project>/memory/` — shared across worktrees, not in the repo.
- `MEMORY.md` is the index: its first **200 lines or 25 KB** load at session start; topic files are read on demand.
- Disable per project with `"autoMemoryEnabled": false`; relocate with `autoMemoryDirectory`.

### Compaction

Automatic as the window approaches its limit; manually via `/compact [focus]`. `/clear` starts over for unrelated
work.

| Survives compaction | Lost to the summary |
|---|---|
| System prompt, project-root CLAUDE.md, unscoped rules, auto memory (re-read from disk) | Conversation details |
| Plan written in plan mode | Context added earlier by hooks |
| Up to 5 most recently modified files read/edited (files > 5,000 tokens only as reference) | Path-scoped rules and nested CLAUDE.md (reload on demand) |
| Invoked skill bodies (capped: 5,000 tokens each, 25,000 total) | |

Consequence: **a rule that must hold for the whole session belongs in the project-root CLAUDE.md or an unscoped
rule**, not in a `paths:`-scoped rule or a one-off instruction in the conversation. `SessionStart` hooks matching
the `compact` source can re-inject context after compaction.

Sources: <https://code.claude.com/docs/en/memory>, <https://code.claude.com/docs/en/context-window>.
