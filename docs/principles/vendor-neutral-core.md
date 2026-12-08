# Principle 8 — Vendor-neutral core, vendor-specific adapters

- **Status:** adopted
- **Applies to:** generic
- **Last verified:** 2026-12-08

## Principle

Principles and practices are stated independently of any tool or vendor. Tool-specific implementations are layered
on top as clearly marked adapters — so the knowledge outlives the tools, and switching or combining tools doesn't
mean starting over.

## Context

Agent tooling changes fast: new harnesses appear, features get renamed, models are replaced. Teams often use several
agents side by side. Knowledge written only in one tool's terms ("put it in CLAUDE.md", "add a PreToolUse hook")
ages with that tool and is useless for the next. Yet purely abstract advice isn't actionable either — people need
the concrete settings file.

## What it means in practice

- **Generic first.** Each document states the idea in vendor-neutral terms (instruction file, hook, permission rule,
  subagent) before mapping it to a tool.
- **Mark tool-specific content.** It lives in its own section ("Mapping to Claude Code") or in `templates/<tool>/`,
  with `Applies to` naming the tool.
- **Prefer open standards** where they exist — MCP for tools, the Agent Skills standard for skills, `AGENTS.md` for
  shared instructions — so artifacts work across agents.
- **Keep adapters thin.** Tool-specific files implement a generic practice; they don't introduce rules of their own.
- **Add tools by adding adapters**, not by rewriting the core.

## Rationale

- The generic core stays valid across tool and model changes; only adapters need re-verification
  ([principle 7](evidence-over-opinion.md)).
- Teams with several agents get one shared set of practices.
- Separation makes it clear which statements are timeless and which carry a `Last verified` date.

## Example

In this repository:

- Every harness document has a generic part and a separate "Mapping to Claude Code" section; every practice states
  the practice generically and gives the Claude Code implementation as one example.
- `templates/generic/` is reserved for vendor-neutral artifacts following the `AGENTS.md` convention,
  `templates/claude-code/` for the Claude Code adapter.
- Skills are documented with the subset of fields the open Agent Skills standard accepts, for portability.

## Anti-patterns

- **Tool-shaped principles** — rules that only make sense in one product's vocabulary.
- **Mixed layers** — generic advice and tool settings interleaved so neither can be updated alone.
- **Adapter drift** — tool-specific files that add rules not backed by a generic practice.
- **Abstract-only** — generic text without any concrete implementation to copy.

## Related

- [ADR 0001 — Scope and principles](../adr/0001-scope-and-principles.md)
- Practices: [Keep shared instructions in AGENTS.md](../practices/shared-instructions-in-agents-md.md), [Date and verify tool-specific claims](../practices/date-and-verify-tool-specific-claims.md)
- Templates: [generic](../../templates/generic/), [claude-code](../../templates/claude-code/)
- Harness: [Overview](../harness/README.md), [Tools and MCP](../harness/tools-and-mcp.md), [Skills](../harness/skills.md)
