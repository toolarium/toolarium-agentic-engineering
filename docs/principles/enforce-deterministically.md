# Principle 3 — Enforce deterministically where possible

- **Status:** adopted
- **Applies to:** generic
- **Last verified:** 2026-12-08

## Principle

Rules that must always hold belong in the harness — permissions, hooks, sandbox, CI — not only in natural-language
instructions. Instructions guide the agent; deterministic mechanisms guarantee the outcome.

## Context

Instructions are followed probabilistically. In a long session they can be overlooked, lost in compaction,
contradicted by another instruction, or overridden by prompt injection. For style and approach that is acceptable.
For rules whose violation causes damage — leaked credentials, destructive commands, unreviewed releases — a rule
that holds "most of the time" is not a rule.

## What it means in practice

- **Classify rules.** Guidance (how to work) stays in instructions; must-hold rules (what must never or always
  happen) get enforced.
- **Push rules down the stack.** The more critical the rule, the more deterministic the layer:
  instruction → permission rule → hook → sandbox / CI.
- **Layer for critical rules.** No single mechanism is complete — permission rules match text, hooks match
  patterns, the sandbox is OS-specific. Combine them.
- **Explain every block.** Enforcement tells the agent why and what to do instead, so it can adapt rather than
  retry.
- **Keep instructions and enforcement aligned.** One line in the instruction file names the rule and where it is
  enforced.

## Rationale

- Deterministic mechanisms run regardless of what the model decides; their behavior can be tested and reviewed like
  code.
- Deny rules win over allow rules at every level and can't be overridden by hooks or the model
  ([permissions](../harness/permissions.md)).
- Enforced rules don't need repeating in instructions, which keeps the always-loaded context small
  ([principle 4](context-is-a-scarce-resource.md)).

## Example

In this repository, the rule *"credentials are never read or written"* is enforced in three layers:

1. `Read` and `Edit` deny rules for credential paths on Linux, macOS and Windows — in the project and in the user
   settings.
2. A `PreToolUse` hook that blocks shell commands naming credential paths — needed because native Windows has no
   sandbox and deny rules only cover recognized shell commands.
3. The sandbox on Linux/macOS, into which the deny rules are merged.

One line in `CLAUDE.md` states the rule. While writing the hook, it blocked a test command of the agent itself —
the rule held without relying on the agent's restraint.

## Anti-patterns

- **Capital-letter rules** — `NEVER`, `IMPORTANT` in prose instead of enforcement.
- **Single-layer security** — trusting command-text matching alone for secrets or network access.
- **Silent enforcement** — blocks without a reason.
- **Enforcing taste** — blocking hooks for style preferences; use formatters instead.

## Related

- [ADR 0001 — Scope and principles](../adr/0001-scope-and-principles.md)
- Practices: [Enforce must-hold rules in the harness](../practices/enforce-rules-in-the-harness.md), [Keep the instruction file lean](../practices/keep-instruction-file-lean.md)
- Patterns: [Layered verification gates](../patterns/layered-verification-gates.md)
- Harness: [Permissions and sandboxing](../harness/permissions.md), [Hooks](../harness/hooks.md)
