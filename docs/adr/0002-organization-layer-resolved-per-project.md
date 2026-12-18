# 0002 – Organization layer resolved per project

- **Status:** accepted
- **Date:** 2026-12-17

## Context

An organization adds rules, deny/ask rules, skills, project types and hooks in the `agentic/` folder of its cb
organization config. cb and common-gradle-build select the organization config **per project**: the project's git
remote URL is matched against `~/.common-build/conf/.cb-custom-config` (longest prefix wins). One user can work for
several organizations side by side.

The first version of the setup took one organization at install time (`$CB_CUSTOM_RUNTIME_CONFIG_PATH/agentic`) and
wrote it into `~/.claude` for all projects, recording it as `organization=` in the properties file to replace its
hooks later. Projects of any other organization got the wrong rules, skills and hooks.

## Decision

- The organization layer is **not installed**. The hooks resolve the project's organization config at runtime
  (`cb --setenv` in the project folder, cached per project; shared include `organization-common.sh`):
  - `project-type-context` (SessionStart) adds the organization's `rules.md`, lists its skills with description and
    `SKILL.md` path, and combines its project-type lists with the base lists.
  - `organization-hooks`, registered once per supported event, runs the matching hooks of the organization's
    `hooks.json`.
  - The data-privacy hooks use the organization's `conf/` folder.
- **Exception — deny/ask rules:** Claude Code's permission rules in `~/.claude/settings.json` apply to every project
  and can't be switched per project. The setup combines the deny/ask rules of all organization configs found.
  Rules only tighten, so the worst case is a rule of one organization also applying in another one's projects.
  Reimplementing Claude Code's permission matching in a hook would be fragile.
- The setup no longer records `organization=`; it reads an old entry once to remove the hooks registered for it.

## Consequences

- Each project gets its own organization's rules, skills and hooks, without changing project files.
- Organization skills are read from their path instead of being loaded through the skill mechanism; Claude sees
  their descriptions only through the session context.
- Organization hooks run through a dispatcher: only `type: command`, matchers as whole-string regular expressions,
  one JSON output per event, no per-hook `timeout`/`shell`. `/hooks` shows the dispatcher, not the organization's
  hooks.
- Every tool call runs the dispatcher; without an organization `hooks.json` it exits after reading the cached
  organization path.
- Without Git Bash (PowerShell setup) no hooks run, so only the organization's deny/ask rules are active.
- Not yet verified against a live cb run: where cb keeps organization configs besides
  `$CB_CUSTOM_RUNTIME_CONFIG_PATH` (assumed `~/.common-build/conf/<host>@<port>_<path>/`). Since checked against the
  common-build source: `~/.common-build/conf/<host>@<port>_<path>/<version>/`, older versions kept (see ADR 0003).
