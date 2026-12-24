# AGENTS.md

Guidance for coding agents working in this repository. Tool-specific additions live in the tool's own file
(e.g. [CLAUDE.md](CLAUDE.md) for Claude Code).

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
  (instruction files, memory, retrieved files, tool results, summaries).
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
  practices/      # Concrete best practices (one practice per file)
  harness/        # Harness concepts and definitions: loop, tools, permissions, hooks, memory, sandboxing
  patterns/       # Reusable workflow patterns (plan→implement→verify, multi-agent fan-out, review loops, …)
  anti-patterns/  # Failure modes observed in practice and how to avoid them
  adr/            # Architecture/decision records for choices made in this repo
  conventions/    # Conventions for this repo's own artifacts (e.g. Bash script style)
bin/              # Setup scripts (agentic-setup.sh/.bat/.ps1) and their includes
user-setup/       # Generic rules, permission rules and subagents (agents/) installed into ~/.claude
skills/           # Generic guideline skills, installed into ~/.claude/skills
project-types/    # Relevant skills per common-gradle-build project type
templates/
  claude-code/    # Claude Code adapter: CLAUDE.md, settings.json, hooks, agents
  generic/        # Vendor-neutral templates following the AGENTS.md convention
evals/            # Eval definitions and harnesses for validating practices
experiments/      # Time-boxed experiments; each with goal, setup, results, conclusion
.claude/          # This repo's own Claude Code config — must follow the practices defined here (dogfooding)
```

## Writing a practice

Each practice in `docs/practices/` is one file `kebab-case-title.md` following the template in
[.claude/skills/new-practice/template.md](.claude/skills/new-practice/template.md).
Status values: `draft` | `proposed` | `adopted` | `deprecated` — only the maintainer sets `adopted`.
`adopted` means accepted as this repository's working standard, not validated by repeated experiments.
Effectiveness claims within an `adopted` document are still scoped to the evidence cited in that document.

Principles, patterns and anti-patterns follow the same spirit: context, the idea, rationale, example.

## Content rules

- **Evidence over opinion.** Back claims with a source, an experiment in `experiments/`, or an eval in `evals/`.
  Mark unvalidated ideas as `draft`.
- **Separate generic from vendor-specific.** State the generic principle first; put tool-specific
  implementation in its own section or in `templates/<tool>/`.
- **Date tool-specific claims.** Agent tooling changes fast — every tool-specific statement needs a
  `Last verified` date. When touching a file, re-check stale claims rather than copying them forward.
- **Don't invent features.** Verify tool behavior against the official documentation before documenting it.
  If uncertain, say so explicitly.
- **Concise and actionable.** Prefer short imperative statements and examples over long prose.
- **Small, composable artifacts.** One practice per file; templates should be usable standalone.
- **Link, don't duplicate.** Cross-reference related content instead of repeating it.

## Working conventions

- Language: English. Format: GitHub-flavored Markdown. Diagrams: Mermaid.
- Scripts are `.sh` (Linux, macOS, Git Bash) — no Python or Node. They use POSIX tools (`grep`, `sed`, `awk`),
  don't assume `jq`, and tolerate CRLF line endings. Hooks are `.sh` (Claude Code runs them with Git Bash on Windows).
- Entry points that must run from the Windows command prompt get a `.bat` (common-build standard). Where batch is not
  enough, the `.bat` calls a PowerShell script (`.ps1`); PowerShell is only ever called through a `.bat` wrapper
  (e.g. `bin/agentic-setup.bat` → `agentic-setup.sh` with Git Bash, else `agentic-setup.ps1`).
- Scripts follow the toolarium script style described in [docs/conventions/bash-scripts.md](docs/conventions/bash-scripts.md)
  (header banner, function banners, `main`, `EOF` footer, tabs, camelCase).
- When adding, renaming or removing content, update the relevant index/README and links.
- Record significant structural decisions as an ADR in `docs/adr/` (`NNNN-title.md`).
- Keep this file lean: it is loaded into every session. Move details into `docs/` and link them here.
- Do not commit secrets, tokens or personal data in examples; use obvious placeholders.

## Collaboration

- Ask questions in the chat as plain text: one question at a time, short, with a recommendation if there is one.
- Go through open decisions one by one: ask the first, wait for the answer, then ask the next. Never list several
  decisions to be answered at once, also not as a numbered list at the end of a message.
- Never use multiple-choice question dialogs or bundle several questions together.

## Boundaries

- Never commit, push or stash with git, also not through scripts, aliases, build tasks or other tools; propose a commit message, the maintainer commits. Also when the maintainer asks for a commit message, or allows a commit as an exception, the maintainer is the only author: no `Co-Authored-By` or other agent attribution.
- Never read or write credentials (keys, tokens, `.env`, OS credential stores).
- Ask before reading anything outside this repository.
- Never relax these rules on your own (see Overrides).

## Overrides

Only the maintainer may override a rule for this project. The agent never relaxes a rule on its own; when the
maintainer asks for an override, the agent applies it and records it here in the same change. Rules from user or
managed settings can't be lifted by project settings.

| Date | Rule | Override | Reason | By |
|---|---|---|---|---|
| — | — | none | — | — |
