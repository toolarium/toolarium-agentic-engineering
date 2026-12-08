# CLAUDE.md

Guidance for Claude (and other coding agents) working in this repository.

## Purpose

`toolarium-agentic-engineering` is a knowledge base and toolbox for **agentic, automated software development**.
It defines, develops and curates best practices for building software with AI agents — how to set up the
harness, structure the work, keep agents safe and effective, and measure the results.

The current focus is the Claude ecosystem (Claude Code, Claude Agent SDK, Claude API), but the repository is
**not vendor-locked**: practices are written vendor-neutral wherever possible, and tool-specific material is
clearly marked as such.

This repository is primarily documentation plus reusable building blocks (templates, configs, hooks, skills,
agent definitions, eval setups). It is not an application.

## Core vocabulary

Use these terms consistently across all content:

- **Agent** — a model running in a loop, calling tools to pursue a goal.
- **Harness** — everything around the model that makes it an agent: the loop, system prompt, tools,
  permissions, hooks, memory, context management, sandboxing. (e.g. Claude Code is a harness.)
- **Context engineering** — deciding what goes into the model's context window, when, and in what form
  (CLAUDE.md, memory, retrieved files, tool results, summaries).
- **Tool / MCP server** — a capability exposed to the agent; MCP is the open protocol for providing them.
- **Skill** — a packaged, on-demand set of instructions/resources for a specific kind of task.
- **Subagent** — an agent spawned by another agent with its own context, usually for delegation or isolation.
- **Hook** — deterministic code the harness runs at defined lifecycle points (before/after tool calls, on stop, …).
- **Guardrail** — any mechanism that constrains agent behavior (permissions, sandbox, hooks, review gates).
- **Eval** — a repeatable test measuring whether an agent/practice actually produces the intended outcome.

## Repository structure

Target layout (create directories as content is added; keep this section in sync):

```
docs/
  principles/     # Foundational, vendor-neutral principles of agentic engineering
  practices/      # Concrete best practices (one practice per file, see template below)
  harness/        # Harness concepts and definitions: loop, tools, permissions, hooks, memory, sandboxing
  patterns/       # Reusable workflow patterns (plan→implement→verify, multi-agent fan-out, review loops, …)
  anti-patterns/  # Failure modes observed in practice and how to avoid them
  adr/            # Architecture/decision records for choices made in this repo
  conventions/    # Conventions for this repo's own artifacts (e.g. Bash script style)
templates/
  claude-code/    # CLAUDE.md templates, settings.json, hooks, skills, agents, slash commands
  generic/        # Vendor-neutral templates following the AGENTS.md convention (AGENTS.md, task specs, review checklists, …)
evals/            # Eval definitions and harnesses for validating practices
experiments/      # Time-boxed experiments; each with goal, setup, results, conclusion
.claude/          # This repo's own Claude Code config — must follow the practices defined here (dogfooding)
```

## Writing a practice

Each practice in `docs/practices/` is one file `kebab-case-title.md` following the template in
[.claude/skills/new-practice/template.md](.claude/skills/new-practice/template.md); create it with `/new-practice <title>`.
Status values: `draft` | `proposed` | `adopted` | `deprecated` — only the maintainer sets `adopted`.

Principles, patterns and anti-patterns follow the same spirit: context, the idea, rationale, example.

## Content rules

- **Evidence over opinion.** Back claims with a source, an experiment in `experiments/`, or an eval in `evals/`.
  Mark unvalidated ideas as `draft`.
- **Separate generic from vendor-specific.** State the generic principle first; put tool-specific
  implementation in its own section or in `templates/<tool>/`.
- **Date tool-specific claims.** Agent tooling changes fast — every tool-specific statement needs a
  `Last verified` date. When touching a file, re-check stale claims rather than copying them forward.
- **Don't invent features.** Verify Claude Code / SDK / API behavior against the official documentation
  before documenting it. If uncertain, say so explicitly.
- **Concise and actionable.** Prefer short imperative statements and examples over long prose.
- **Small, composable artifacts.** One practice per file; templates should be usable standalone.
- **Link, don't duplicate.** Cross-reference related content instead of repeating it.

## Working conventions

- Language: English. Format: GitHub-flavored Markdown. Diagrams: Mermaid.
- Scripts and hooks are Bash scripts (`.sh`) — no Python or Node. They must run on Linux, macOS and Windows
  (Git Bash, which Claude Code uses on Windows): stick to POSIX tools (`grep`, `sed`, `awk`), don't assume `jq`,
  and tolerate CRLF line endings.
- Scripts follow the toolarium script style described in [docs/conventions/bash-scripts.md](docs/conventions/bash-scripts.md)
  (header banner, function banners, `main`, `EOF` footer, tabs, camelCase).
- Claude never runs `git commit` or `git push` (enforced by deny rules); the maintainer commits.
- Claude never reads or writes credentials (keys, tokens, `.env`, OS credential stores) and asks before any read
  outside the project (enforced by deny rules, disabled auto/bypass modes and a PreToolUse hook).
- When adding, renaming or removing content, update the relevant index/README and links.
- Record significant structural decisions as an ADR in `docs/adr/` (`NNNN-title.md`).
- Keep this CLAUDE.md lean: it is loaded into every session. Move details into `docs/` and link them here.
- Do not commit secrets, tokens or personal data in examples; use obvious placeholders.

## Overrides

Only the maintainer may override a rule for this project. Claude never relaxes a rule on its own; when the
maintainer asks for an override, Claude applies it and records it here in the same change. Rules from user or
managed settings can't be lifted by project settings (deny wins across all levels).

| Date | Rule | Override | Reason | By |
|---|---|---|---|---|
| — | — | none | — | — |
