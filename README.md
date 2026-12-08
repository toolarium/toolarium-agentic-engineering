# toolarium-agentic-engineering

Best practices, patterns and reusable building blocks for **agentic, automated software development**.

This repository collects and develops know-how on how to build software with AI agents: how to set up the
harness, structure the work, keep agents safe and effective, and measure whether it actually works.
The current focus is the Claude ecosystem (Claude Code, Claude Agent SDK, Claude API); the core content is
kept vendor-neutral, tool-specific material is clearly marked.

## Contents

| Directory | What it contains |
|---|---|
| [docs/principles](docs/principles/) | Foundational, vendor-neutral principles |
| [docs/practices](docs/practices/) | Concrete best practices, one per file |
| [docs/harness](docs/harness/) | Harness concepts: loop, tools, permissions, hooks, memory, sandboxing |
| [docs/patterns](docs/patterns/) | Reusable workflow patterns |
| [docs/anti-patterns](docs/anti-patterns/) | Observed failure modes and how to avoid them |
| [docs/adr](docs/adr/) | Decision records for this repository |
| [docs/conventions](docs/conventions/) | Conventions for this repository's own artifacts (e.g. Bash scripts) |
| [templates/claude-code](templates/claude-code/) | Claude Code templates: CLAUDE.md, settings, hooks, skills, agents |
| [templates/generic](templates/generic/) | Vendor-neutral templates (AGENTS.md convention) |
| [evals](evals/) | Evals that validate practices |
| [experiments](experiments/) | Time-boxed experiments with results |

Start with [ADR 0001 – Scope and principles](docs/adr/0001-scope-and-principles.md).

## Contributing

Contributions follow the rules in [AGENTS.md](AGENTS.md) — they apply to humans and agents alike.
In short: one topic per file, evidence over opinion, generic first and tool-specific second,
and every tool-specific claim carries a `Last verified` date.

## License

Licensed under the [Apache License, Version 2.0](LICENSE).
