# Principle 9 — Dogfooding

- **Status:** adopted
- **Applies to:** generic
- **Last verified:** 2026-12-08

## Principle

This repository applies its own practices to itself. Every practice, template and configuration it recommends is
used here first — so recommendations are tested in real work, and gaps surface before others adopt them.

## Context

Best-practice collections often describe an ideal nobody actually follows. Advice that was never applied hides its
friction: rules that are impractical, templates that don't run, settings that block the work they should protect.
Using the practices daily is the cheapest and most honest test.

## What it means in practice

- **Use before recommending.** A template or configuration is run in this repository before it is published.
- **The repo's own setup is an example.** `.claude/` follows the practices it documents — lean `CLAUDE.md`,
  enforced rules, hooks with precise feedback, a skill for recurring work.
- **Feed experience back.** When applying a practice reveals a problem, fix the practice, not just the instance.
- **Cite the repository as evidence.** Practices show how they are applied here ("Evidence in this repository").
- **Be honest about gaps.** Where a practice isn't applied here yet, say so.

## Rationale

- Real use exposes problems that review alone misses ([principle 7](evidence-over-opinion.md)).
- A working example is more convincing and easier to adopt than a description.
- It keeps the repository consistent: rules enforced on others are enforced on its own work too.

## Example

Applying the practices to this repository changed them:

- Testing the doc-header hook here found that Windows paths weren't recognized — fixed before the hook became a
  documented example.
- Running the credential hook here blocked the agent's own test command — confirming the rule holds, and leading to
  test scripts that don't name credential paths themselves.
- The maintainer's corrections during real use — Bash instead of Python, `deny` instead of `ask` for commits,
  blocking credential writes and not only reads, `cb` instead of `gradlew` — went into the templates and docs for
  everyone.

## Anti-patterns

- **Do as I say** — publishing practices the authors don't follow themselves.
- **Untested templates** — configurations recommended without ever having run.
- **Fixing only locally** — correcting a problem in the repo's own setup but not in the practice or template.

## Related

- [ADR 0001 — Scope and principles](../adr/0001-scope-and-principles.md)
- Practices: [Test templates in your own repo first](../practices/test-templates-in-own-repo.md)
- This repository's setup: [CLAUDE.md](../../CLAUDE.md), [.claude/settings.json](../../.claude/settings.json)
- [Templates](../../templates/claude-code/)
