# toolarium-agentic-engineering

Best practices, patterns and reusable building blocks for **agentic, automated software development**.

This repository collects and develops know-how on how to build software with AI agents: how to set up the
harness, structure the work, keep agents safe and effective, and measure whether it actually works.
The current focus is the Claude ecosystem (Claude Code, Claude Agent SDK, Claude API); the core content is
kept vendor-neutral, tool-specific material is clearly marked.

## Installation

The installation sets up Claude Code for **all your projects** with the generic rules and protections of this
repository. It changes only your Claude Code user folder (`~/.claude`, or `$CLAUDE_CONFIG_DIR`).

There are two ways to install it; both run the same setup and give the same result:

| | common-build (recommended) | Setup scripts |
|---|---|---|
| Needs | [common-build](https://github.com/toolarium/common-build) (`cb`) | nothing besides this package |
| Install | `cb --install agentic-engineering` | download and extract a release, run the setup script |
| Update | `cb --install agentic-engineering` once a new default version is defined | extract the new release, run the setup script again |
| Location | your devtools folder | any folder you choose |

### Option 1: common-build (recommended)

```
cb --install agentic-engineering
```

`cb` downloads the release of its default version, extracts it into your devtools folder and runs the setup script
(`bin/agentic-setup.sh`, on Windows `bin\agentic-setup.bat`). To update, run the same command once a new default
version is available.

### Option 2: setup scripts

Without `cb`, download and extract a release archive from the
[releases](https://github.com/toolarium/toolarium-agentic-engineering/releases) (or clone the repository), then run:

| Platform | Command |
|---|---|
| Linux, macOS, Git Bash | `bin/agentic-setup.sh` |
| Windows command prompt | `bin\agentic-setup.bat` |

`bin\agentic-setup.bat` uses Git Bash when it is installed; without Git it falls back to PowerShell
(`agentic-setup.ps1`), which installs everything except the hooks (they need Bash).
Option: `--claude-dir <dir>` to set up another Claude folder.

Keep the extracted folder: your setup references the rules and hooks in it. After moving it or installing a new
version, run the setup again.

### What the setup does

| File in `~/.claude` | Change |
|---|---|
| `CLAUDE.md` | Adds a marked block that imports [user-setup/rules.md](user-setup/rules.md): collaboration, workflow, boundaries, toolarium conventions |
| `settings.json` | Adds the rules of [user-setup/permissions.txt](user-setup/permissions.txt) (deny `git commit`/`git push` and reading or writing credentials, ask before `git stash`), disables the `auto` and `bypassPermissions` modes, and registers the hooks [block-credential-access](templates/claude-code/hooks/block-credential-access.sh) and [check-override-recorded](templates/claude-code/hooks/check-override-recorded.sh) |
| `toolarium-agentic-engineering.managed` | The rules added by the setup, so an update can remove rules that are no longer listed |
| `toolarium-agentic-engineering.properties` | Installed version, folder and date |

- **Your own settings stay:** keys, rules, hooks and text you added yourself are never changed or removed.
- **Backups:** every changed file is copied to `<file>.<timestamp>.bak` first.
- **Repeatable:** running the setup again changes nothing if nothing is new.
- **Safe on errors:** if `settings.json` is not valid JSON, nothing is changed.

To remove the setup, delete the marked block from `CLAUDE.md` and restore `settings.json` from a backup.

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
| [bin](bin/) | Setup scripts (`agentic-setup.sh`, `.bat`, `.ps1`) |
| [user-setup](user-setup/) | Generic rules and permission rules installed into `~/.claude` |
| [test](test/) | Test scripts for the setup and the hooks |
| [evals](evals/) | Evals that validate practices |
| [experiments](experiments/) | Time-boxed experiments with results |

Start with [ADR 0001 – Scope and principles](docs/adr/0001-scope-and-principles.md).

## Contributing

Contributions follow the rules in [AGENTS.md](AGENTS.md) — they apply to humans and agents alike.
In short: one topic per file, evidence over opinion, generic first and tool-specific second,
and every tool-specific claim carries a `Last verified` date.

## License

Licensed under the [Apache License, Version 2.0](LICENSE).
