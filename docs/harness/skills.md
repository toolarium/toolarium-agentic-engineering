# Skills

- **Status:** adopted
- **Applies to:** generic (with Claude Code mapping)
- **Last verified:** 2026-12-08 (Claude Code 2.1.310)

## Definition

A **skill** is a packaged unit of task-specific know-how — instructions, plus optional reference files and
scripts — that the agent loads **only when it is needed**. Up front, the agent sees just a short description;
the full content enters the context when the skill is invoked, either by the agent itself (because the task
matches the description) or explicitly by a human.

Skills apply [ADR 0001, principle 4](../adr/0001-scope-and-principles.md) — context is scarce — to procedural
knowledge: long procedures and references cost almost nothing until they are used.

## Progressive disclosure

```mermaid
flowchart LR
    A["Session start:<br/>name + description"] -->|task matches or /invoke| B["Invocation:<br/>full instructions"]
    B -->|instructions reference it| C["On demand:<br/>reference files, scripts"]
```

| Stage | What is in context | Cost |
|---|---|---|
| Discovery | Name and description of every available skill | Small, permanent |
| Invocation | The skill's instructions | Only when used |
| Execution | Referenced files read; scripts executed (output only) | Only what the task needs |

## Where knowledge belongs

| Knowledge | Mechanism | Why |
|---|---|---|
| Facts needed in every session (purpose, conventions, commands) | Instruction file (CLAUDE.md / AGENTS.md) | Always loaded, so it must be short |
| Rules for one part of the codebase | Scoped rules | Load only when matching files are touched |
| Procedures and long references (release steps, API guides, review checklists) | **Skill** | Loaded only when the task needs it |
| Self-contained work whose details shouldn't fill the main context | Subagent | Runs in its own context, returns a summary |
| Rules that must always hold | Hook / permission | Deterministic, independent of the model |

Signal that a skill is due: the same instructions get pasted into chats repeatedly, or a section of the instruction
file has grown from a *fact* into a *procedure*.

## Design guidelines

- **The description is the trigger.** Write what the skill does and when to use it, key use case first. A vague
  description means the skill is never — or always — chosen.
- **Keep the main file concise and imperative.** State what to do, not the story behind it; every line is
  context cost once loaded.
- **Split long material.** Keep the main instructions short and move references and examples into separate files
  that the instructions point to.
- **Prefer scripts for deterministic steps.** A script executes reliably and only its output enters the context.
  In this repository scripts are Bash ([conventions](../conventions/bash-scripts.md)).
- **Guard side effects.** Skills that deploy, publish or send should only run when a human invokes them
  explicitly.
- **Write standing guidance, not one-time steps.** A loaded skill stays in the conversation; phrase it so it
  remains correct for later turns.
- **Version and review skills like code** — a project skill shapes the behavior of every contributor's agent.

## Anti-patterns

- **The everything skill** — one huge skill covering many tasks; it loads too much and triggers unreliably.
- **Procedures in the always-on instruction file** — permanent context cost for knowledge needed occasionally.
- **Automatic invocation of side-effect skills** — a deploy or publish skill the agent can trigger on its own.
- **Untrusted third-party skills** — instructions and scripts from unknown sources run with your permissions;
  read them before installing.

## Mapping to Claude Code

### Structure

A skill is a directory with a `SKILL.md` (YAML frontmatter on the very first line, then Markdown instructions):

```text
.claude/skills/new-practice/
├── SKILL.md          # instructions (keep under 500 lines)
├── template.md       # loaded when the instructions reference it
└── scripts/
    └── check.sh      # executed, not loaded
```

```markdown
---
description: Creates a new practice in docs/practices from the repository template. Use when the user wants to add or draft a best practice.
argument-hint: [practice-title]
---

1. Create `docs/practices/<kebab-case-title>.md` from [template.md](template.md).
2. Set Status to `draft` and Last verified to today's date.
3. Link the principle(s) from ADR 0001 that the practice implements.
4. Add the practice to the index in `docs/practices/README.md`.
```

`` !`command` `` in a skill runs the command and inlines its output before Claude sees the skill
(dynamic context).

### Key frontmatter fields

| Field | Purpose |
|---|---|
| `description` (+ `when_to_use`) | Trigger text; combined listing truncated at 1,536 characters |
| `name` | `/` command name; defaults to the directory name |
| `disable-model-invocation: true` | Only a human can invoke it (use for side effects such as deploy, publish) |
| `user-invocable: false` | Only Claude invokes it (background knowledge) |
| `allowed-tools` / `disallowed-tools` | Pre-approved / removed tools while the skill is active |
| `context: fork` (+ `agent`) | Run the skill as a task in a subagent |
| `paths` | Globs of files that activate the skill |
| `arguments`, `argument-hint` | Arguments for `/name <args>` |
| `hooks`, `model`, `effort`, `shell` | Skill-scoped hooks, model, effort, shell for `!` commands |

Unknown fields are ignored silently.

### Locations

| Location | Scope |
|---|---|
| Managed (enterprise) | Organization; wins on name collisions |
| `~/.claude/skills/<name>/` | Personal, all projects |
| `.claude/skills/<name>/` | Project (commit it) |
| `<subdir>/.claude/skills/` | Loads when Claude works in that subdirectory |
| Plugin `skills/` | Namespaced as `/plugin:skill` |

Collision order: enterprise > personal > project.

### Behavior

- **Loading:** descriptions at startup; the body enters the conversation as one message on invocation and stays;
  supporting files on demand.
- **Compaction:** the most recent invocation of each skill is re-attached, first 5,000 tokens each, 25,000 tokens
  in total — put the most important instructions at the top.
- **Commands:** `.claude/commands/*.md` still work but have been merged into skills; prefer skills for new work.
- **Subagents:** a subagent's `skills` field preloads skills in full into its context.
- **Open standard:** skills follow the [Agent Skills](https://agentskills.io) standard. Outside Claude Code only
  `name`, `description`, `license`, `compatibility`, `metadata` and `allowed-tools` are accepted — keep shared
  skills to those fields.

Source: <https://code.claude.com/docs/en/skills>.
