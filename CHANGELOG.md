# Changelog

All notable changes to this project are documented in this file.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/); versions follow
[Semantic Versioning](https://semver.org/).

## [0.4.0]

### Added
- Principles (ADR 0001 and nine principle documents), harness definitions and first practices.
- Claude Code and vendor-neutral (`AGENTS.md`) templates, including hooks for credential protection, override
  recording, linting and tests.
- User setup installed by `cb --install agentic-engineering`: `bin/agentic-setup.sh` (Linux, macOS, Git Bash),
  `bin/agentic-setup.bat` (Windows; falls back to `agentic-setup.ps1` without Git Bash). Imports the generic rules
  into `~/.claude/CLAUDE.md` and merges permission rules, locked modes and hooks into `~/.claude/settings.json`,
  keeping the user's own settings.
- Test scripts (`test/bin/`) and GitHub workflows for tests and releases.
- Project opt-out: `.toolarium-agentic-engineering` with `hooks=off` switches the hooks off for a project, only
  together with a recorded Overrides entry; the agent may not change the file.
