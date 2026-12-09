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
- Guideline skills (`skills/`) for build, Java coding standards and testing, documentation, Dockerfile, Liquibase
  and Quarkus (build, application properties, service access with internal vs. external services — circuit breaker
  only for external ones, Prometheus metrics, health checks, migrations 3.20 → 3.40 and 3.40 → 4.0), loaded only when
  a task needs them.
- Project types (`project-types/`): the `project-type-context` SessionStart hook adds the relevant skills of the
  project's `projectType` (gradle.properties) to the session, without changing project files.
- Organization layer: an `agentic/` folder in the cb organization config adds rules, deny/ask rules, skills and
  project-type lists (`--organization <dir>`, default `$CB_CUSTOM_RUNTIME_CONFIG_PATH/agentic`).
- Organization hooks: `agentic/hooks.json` registers the organization's hooks; commands reference their scripts
  through `${AGENTIC_ORGANIZATION_DIR}`, hooks of the previous organization version are replaced.
- Data-privacy hooks: protected words from `custom-data-protection-words.txt` (organization `conf/` combined with
  the project's `conf/`) are replaced by deterministic tokens `p_<12 hex>` (keyed SHA-256, case-insensitive, also
  inside camelCase and `_` identifiers, original spelling kept) on `Read` and in the output of `Bash`, `Grep`, `Glob`,
  `WebFetch`, `WebSearch` and MCP tools, and restored in the input of `Edit`, `Write`, `Bash` and `Grep` and in
  written files. Word list, key and session lookup are denied for reading and editing. Reduces what reaches the
  model, not a guarantee (see README, Data privacy).
- Project opt-out: `.toolarium-agentic-engineering` with `hooks=off` switches the hooks off for a project, only
  together with a recorded Overrides entry; the agent may not change the file.
