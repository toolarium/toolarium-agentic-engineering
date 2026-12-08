# Generic templates

Vendor-neutral templates following the [AGENTS.md](https://agents.md) convention — usable with any coding agent.
Tool-specific adapters live next to this folder (e.g. [claude-code](../claude-code/)).

- **Last verified:** 2026-12-08 (Claude Code 2.1.310 for the Claude Code notes)

| Template | Copy to | Implements |
|---|---|---|
| [AGENTS.md](AGENTS.md) | `AGENTS.md` (repository root) | [Keep the instruction file lean](../../docs/practices/keep-instruction-file-lean.md), [Principle 8](../../docs/principles/vendor-neutral-core.md) |

## Using AGENTS.md with Claude Code

Claude Code reads `AGENTS.md` directly when the repository has **no** `CLAUDE.md` (v2.1.277+). When you also need
Claude-specific content, keep the shared instructions in `AGENTS.md` and import it from a thin `CLAUDE.md`:

```markdown
# CLAUDE.md

@AGENTS.md

## Claude Code

- Enforcement: `.claude/settings.json` (deny rules, hooks) — see templates/claude-code/.
```

One source of truth for all agents; `CLAUDE.md` only adds what is specific to Claude Code. Enforcement (permission
rules, hooks, sandbox) still comes from the tool's own configuration — an instruction file only describes the rules.

Source: <https://code.claude.com/docs/en/memory>.
