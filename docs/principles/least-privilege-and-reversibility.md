# Principle 5 — Least privilege and reversibility

- **Status:** adopted
- **Applies to:** generic
- **Last verified:** 2026-12-08

## Principle

Agents get only the access a task needs — nothing more. Prefer actions that can be undone; gate actions that can't
be undone or that reach outside the workspace behind a human decision, or deny them entirely.

## Context

An agent acts with the permissions of the environment it runs in — often the developer's own account, with access to
the whole machine, credentials, networks and production systems. A misunderstanding, a bug in a tool, or a prompt
injection hidden in fetched content can turn that access into damage. The question is not whether an agent will make
a wrong move, but how much harm the wrong move can do.

## What it means in practice

- **Start restrictive, open up on observed need.** Allow what the task proves it needs; don't pre-grant "just in
  case".
- **The project is the workspace.** Reading inside it is routine; anything outside is asked; credentials are never
  accessible — reading or writing.
- **Gate by consequence, not by tool.** `git status` and `git push` are the same tool with different risk;
  read-only and local, reversible actions run freely, outward-facing or irreversible ones are asked or denied.
- **Prefer reversible paths.** Work in branches and worktrees, keep changes in the working tree for review, back up
  before overwriting configuration.
- **Scope delegated access.** Subagents and tools get role-specific permissions — researchers and reviewers read,
  only implementers write.
- **Limit the blast radius.** Sandboxes, containers and narrow credentials bound what a compromised or mistaken
  agent can reach.

## Rationale

- The damage of a mistake is bounded by the access available at that moment.
- Reversible actions turn mistakes into cheap corrections; irreversible ones need a human decision
  ([principle 1](humans-own-intent-and-accountability.md)).
- Prompt injection can't be fully prevented; limiting access is the reliable defense
  ([tools and MCP](../harness/tools-and-mcp.md#trusting-tools)).

## Example

In this repository:

- Inside the project, reading is routine; every read outside it is asked — `auto` and `bypassPermissions` modes are
  disabled so no classifier or bypass decides instead.
- Credentials are denied for both reading and writing, on Linux, macOS and Windows.
- `git commit` and `git push` are denied, `git stash` is asked — changes stay in the working tree for the maintainer
  to review.
- Before changing the user's global settings, a timestamped backup was made.

## Anti-patterns

- **Full access by default** — running agents unrestricted on a workstation with all credentials loaded.
- **Shared admin tokens** for agent tools and MCP servers.
- **Irreversible by habit** — force pushes, deletions, production changes without a gate.
- **Prompt fatigue** — asking for everything until approvals become reflexive; allow routine, gate what matters.

## Related

- [ADR 0001 — Scope and principles](../adr/0001-scope-and-principles.md)
- Practices: [Enforce must-hold rules in the harness](../practices/enforce-rules-in-the-harness.md), [Delegate noisy work to subagents](../practices/delegate-noisy-work-to-subagents.md)
- Patterns: [Research fan-out with subagents](../patterns/research-fan-out.md), [Writer–reviewer loop](../patterns/writer-reviewer-loop.md)
- Harness: [Permissions and sandboxing](../harness/permissions.md), [Subagents](../harness/subagents.md),
  [Tools and MCP](../harness/tools-and-mcp.md)
