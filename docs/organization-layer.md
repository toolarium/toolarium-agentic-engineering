# Organization layer

An organization adds its own rules, permissions, guidelines, project types and hooks on top of this repository —
without forking it. The layers are combined; each layer only adds to the one below and never weakens it:

| Layer | Contains | Lives in |
|---|---|---|
| 1. toolarium-agentic-engineering | generic rules, permissions, hooks, guideline skills, project-type lists | this repository, installed by `cb --install agentic-engineering` |
| 2. General config (optional) | the same as layer 3, shared by several organizations | its own repository, fetched into `parent/` of each organization config that inherits it (see [Inheriting a general config](#inheriting-a-general-config-parent)) |
| 3. Organization | organization rules, additional deny/ask rules, organization skills, project-type lists, hooks | the `agentic/` folder of the organization's cb organization config |
| 4. Project | `AGENTS.md` / `CLAUDE.md`, project settings, Overrides | the project repository |

## One organization per project

cb selects the organization config **per project**: it matches the project's git remote URL against the patterns in
`~/.common-build/conf/.cb-custom-config` (longest match wins), the same way common-gradle-build does on every build.
One user can work for several organizations side by side.

The organization layer is therefore **not installed** into `~/.claude`. The hooks resolve it at runtime: they run
`cb --setenv` in the project folder and use `$CB_CUSTOM_RUNTIME_CONFIG_PATH/agentic` (cached per project for 8 hours;
without cb, `CB_CUSTOM_RUNTIME_CONFIG_PATH` of the environment is used). The only exception are the deny/ask rules,
see `permissions.txt` below.

## Layout of the `agentic/` folder

In the organization config repository (the repository `CB_CUSTOM_CONFIG` points to):

```
agentic/
  rules.md              ← always loaded: short organization rules (keep it lean)
  definition-of-done.md ← always loaded: the organization's Definition of Done (adds to the agent part)
  permissions.txt       ← additional rules, one per line: deny <rule> | ask <rule>
  skills/
    <name>/SKILL.md     ← organization guidelines, read only when the task needs them
  project-types/
    <type>.txt          ← skills relevant for a project type; "include <type>" reuses a list
  hooks.json            ← organization hooks, same format as "hooks" in settings.json
  hooks/                ← the organization's hook scripts (any name)
```

All parts are optional. Next to `agentic/`, the organization's `conf/` folder can hold the data-privacy files
`custom-data-protection-words.txt` (protected words) and `custom-data-protection-key.txt` (shared token key); see
[Data privacy](../README.md#data-privacy). Don't add a `parent/` folder to the repository: in the local
copy cb keeps, `parent/` holds the fetched general config (see
[Inheriting a general config](#inheriting-a-general-config-parent)).

- **`rules.md`** is added to the session context at session start (by the `project-type-context` hook) for projects
  of the organization — keep it to the few rules that must always be present.
- **`definition-of-done.md`** is added after `rules.md`, the same way. The agent part of the Definition of Done
  comes with the generic user rules; the organization adds its team items, the project adds its own in its
  `AGENTS.md` (see [Human roles and agent support](practices/human-roles-and-agent-support.md)).
- **`permissions.txt`** may only contain `deny` and `ask` rules; other lines are ignored with a warning. An
  organization can tighten the base, never loosen it. Claude Code's permission rules in `~/.claude/settings.json`
  apply to every project and can't be switched per project, so the setup combines the deny/ask rules of **all**
  organization configs it finds: `$CB_CUSTOM_RUNTIME_CONFIG_PATH/agentic`, the current version of every config in
  `~/.common-build/conf/` and every `--organization <dir>`, each with the `parent/agentic` of its general config. A
  rule of one organization therefore also applies in the projects of another one. cb keeps older versions of a
  config on disk; only the version cb currently uses counts (the newest `<date>.tsp`, else `version=` in
  `lastCheck.properties`).
- **`skills/`** are not installed. At session start, the hook lists each layer's skills folder once and then name
  and `description` of every skill; Claude reads `<folder>/<name>/SKILL.md` when the task touches its topic. Write a
  precise `description` (what the skill covers and *when* to use it), **at most about 150 characters** (see
  [Size of the session-start context](#size-of-the-session-start-context)). Prefix skill names with the organization
  (e.g. `acme-event-client`).
- **`project-types/<type>.txt`** adds the organization's skills to a project type. The organization list is combined
  with the base list `project-types/<type>.txt`; `include <type>` reuses another type's list (for example
  `quarkus-database` includes `quarkus`).
- **`hooks.json`** holds the organization's hooks, in the same format as `"hooks"` in `settings.json`. They are not
  registered in `settings.json`: the `organization-hooks` dispatcher hook, registered once per event, runs the
  matching hooks of the project's organization.
  - Supported events: `SessionStart`, `UserPromptSubmit`, `PreToolUse`, `PostToolUse`, `Stop`.
  - `matcher` is a regular expression that must match the whole tool name (`PreToolUse`, `PostToolUse`) or the
    session source (`SessionStart`); missing, `""` or `*` match everything. Only `"type": "command"` is supported;
    `timeout` and `shell` are ignored (each command runs with `bash`).
  - Each command runs in the project folder, gets the hook input on stdin and `AGENTIC_ORGANIZATION_DIR` (the
    `agentic/` folder its `hooks.json` belongs to) in the environment — reference scripts as
    `${AGENTIC_ORGANIZATION_DIR}/hooks/<name>.sh`.
  - Exit code 2 blocks (stderr is passed on) and stops the remaining hooks of the event; other non-zero exit codes
    are reported on stderr.
  - Output: the first JSON output is passed on to Claude Code; further JSON output is dropped with a warning, so
    let only one hook per event return JSON. Plain text output is combined and passed on if no hook printed JSON.
  - The project opt-out (`hooks=off` in `.toolarium-agentic-engineering` with an Overrides row) also switches the
    organization hooks off.

Example `agentic/hooks.json`:

```json
{
  "PreToolUse": [
    {
      "matcher": "Read",
      "hooks": [
        { "type": "command", "command": "bash \"${AGENTIC_ORGANIZATION_DIR}/hooks/check-read.sh\"" }
      ]
    }
  ]
}
```

Example `agentic/project-types/quarkus.txt`:

```
# organization skills for Quarkus services
acme-event-client
acme-permission-client
acme-quarkus-application-properties
```

## Inheriting a general config (`parent/`)

Several organizations can share a general config (e.g. a group of companies). It is a git repository with the same
layout as an organization config (`agentic/`, `conf/`). cb fetches only the one config a project matches, so the
organization fetches its general config itself, from its own `bin/cb-custom.sh` and `bin/cb-custom.bat`. cb calls
them with `custom-config-update-end` after each update check; the cb sample scripts already route it to
`customConfigUpdateEnd` (sh) and `:CUSTOM_CONFIG_UPDATE_END` (bat), so only their body is filled in:

```bash
customConfigUpdateEnd() {
	agenticBin="$CB_HOME/current/agentic-engineering/bin"
	[ -f "$agenticBin/agentic-parent-update.sh" ] && bash "$agenticBin/agentic-parent-update.sh" "https://git.example.com/group/general-config.git"
	[ -f "$agenticBin/agentic-setup.sh" ] && bash "$agenticBin/agentic-setup.sh"
	return 0
}
```

```bat
:CUSTOM_CONFIG_UPDATE_END
set "AGENTIC_BIN=%CB_HOME%\current\agentic-engineering\bin"
if exist "%AGENTIC_BIN%\agentic-parent-update.bat" call "%AGENTIC_BIN%\agentic-parent-update.bat" https://git.example.com/group/general-config.git
if exist "%AGENTIC_BIN%\agentic-setup.bat" call "%AGENTIC_BIN%\agentic-setup.bat"
goto CUSTOM_END
```

The setup call is optional; it applies changed deny/ask rules right away (see below).

`agentic-parent-update` clones the general config (depth 1) into `$CB_CUSTOM_RUNTIME_CONFIG_PATH/parent/`. It swaps
the new copy in only after a successful fetch, keeps the previous copy otherwise, and never fails the caller. Only
one level is supported: a `parent/` folder inside the general config is ignored.

How the general config is combined with the organization:

| Part | Combined |
|---|---|
| `rules.md`, `definition-of-done.md` | both added, the general one first |
| `skills/` | both listed; an organization skill replaces a general skill of the same name |
| `project-types/<type>.txt` | base, general and organization lists combined |
| `hooks.json` | both run, the general hooks first, each with its own `AGENTIC_ORGANIZATION_DIR` |
| `permissions.txt` | part of the union at install time (see above) |
| `conf/custom-data-protection-words.txt` | organization, general and project lists combined |
| `conf/custom-data-protection-key.txt` | the first one found: organization, general, project, else the local key |

## How the layers are activated

1. `cb --install agentic-engineering` installs layer 1 and runs the setup.
2. At the start of every session, the `project-type-context` hook resolves the project's organization and adds the
   `rules.md` and skills (name and description, within the
   [size budget](#size-of-the-session-start-context)) of the organization and its general config, plus the relevant skills
   of the project type of all layers, to the context — a few hundred tokens instead of the full guidelines. During
   the session, `organization-hooks` runs the hooks of both and the data-privacy hooks use both `conf/` folders.
3. New or changed organization deny/ask rules need a new setup run. cb runs it after installing a new version; to
   pick up organization changes right away, the organization can run it from its `bin/cb-custom.sh` and
   `bin/cb-custom.bat` in `customConfigUpdateEnd` / `:CUSTOM_CONFIG_UPDATE_END` (lifecycle hook
   `custom-config-update-end`), as in the example of [Inheriting a general config](#inheriting-a-general-config-parent)
   — without the `agentic-parent-update` line if there is no general config.

   Checked against the common-build source (`bin/cb`, `bin/include/update-cb-custom-home.sh`; last verified
   2026-12-18), not yet in a live run: cb keeps each config in `~/.common-build/conf/<host>@<port>_<path>/<version>/`
   (`CB_CUSTOM_RUNTIME_CONFIG_PATH` is the version folder), keeps older versions, and `cb --setenv` selects the config
   by the git remote of the current folder without fetching.

Without Git Bash (Windows, PowerShell setup), no hooks are registered, so only the organization's deny/ask rules are
active.

## Size of the session-start context

Claude Code caps a hook's `additionalContext` at 10,000 characters. Above that it keeps only a preview of the first
2,000 characters and saves the rest to a file that Claude is not asked to read
([hooks reference](https://code.claude.com/docs/en/hooks#json-output), last verified 2026-12-21). Everything after
the preview, such as most of the skills, would be lost.

The `project-type-context` hook therefore keeps its context within a **budget of 8,000 characters**:

1. Project type, `rules.md` and `definition-of-done.md` of both layers come first and are never shortened.
2. The skills get the rest of the budget. If the full descriptions don't fit, they are shortened at a word boundary
   (to the same maximum length, at least 60 characters); if that doesn't fit either, only the skill names are
   listed. One line in the context says so.
3. If the context still exceeds 10,000 characters — rules and Definition of Done too large, or far too many skills —
   the hook puts a warning at the start of the context (so it is within the preview) and returns it as
   `systemMessage`, a warning shown to the user. The part after the preview, such as skill names, is then lost:
   shorten the organization config.

To keep the full descriptions, keep the total small:

| Part | Recommended size |
|---|---|
| `rules.md` + `definition-of-done.md` (both layers) | together under 2,000 characters |
| skill `description` | at most about 150 characters; with the name and the list markup about 200 per skill |
| number of skills (both layers) | up to about 30 with full descriptions; with names only, about 6,000 characters of names (`- <name>` per line, about 150–250 skills) |

Prefer fewer, broader skills over many narrow ones.

## Why skills instead of imports

Guidelines imported into `CLAUDE.md` are loaded completely in every session. Measured on an existing organization
configuration, a Quarkus project loaded about 60,000 tokens of guidelines before any work started. As skills, only
one-line descriptions are always present (about 40 tokens each); a guideline's full text loads when the task needs
it. See [Skills](harness/skills.md) and [Context is a scarce resource](principles/context-is-a-scarce-resource.md).

## Migrating an existing organization configuration

For an organization that today imports guidelines from type files (`types/<type>.md` with `@…/guidelines/…` lines):

| Today | In the `agentic/` folder |
|---|---|
| `guidelines/<topic>/<name>.md` (organization-specific) | `skills/<org>-<name>/SKILL.md`: add front matter with `name` and a `description` stating when to use it |
| generic guidelines already provided by layer 1 (build, coding standards, testing, documentation, Dockerfile, Liquibase, Quarkus build, application properties, service access, Prometheus metrics, health checks and migrations) | drop them, or keep only the organization-specific additions as a separate skill |
| `types/<type>.md` (list of imports) | `project-types/<type>.txt` listing only the organization's skills; the base list is combined automatically |
| skills (`skills/<name>/`) | `skills/<name>/` unchanged |
| short, always-relevant rules (e.g. data privacy summary) | `rules.md` |
| a script that writes project `CLAUDE.md` files, plugin registration | not needed any more — the hooks add rules, skills and project types per project without changing project files |
| hooks registered manually in `~/.claude/settings.json` (e.g. data-privacy hooks) | `hooks.json` plus the scripts in `hooks/`, referenced through `${AGENTIC_ORGANIZATION_DIR}`; drop hooks layer 1 already provides (e.g. data privacy) |

## Testing organization hooks

1. **Behaviour** — test each hook script by feeding it the hook input JSON on stdin and checking its output and exit
   code, as `test/bin/agentic-hooks-test` does for the toolarium hooks.
2. **Dispatch** — run the dispatcher in a project of the organization:
   `echo '{"hook_event_name":"PreToolUse","tool_name":"Read","tool_input":{"file_path":"x"}}' | bash <install>/templates/claude-code/hooks/organization-hooks.sh`.
3. **Live** — start Claude Code in a project of the organization and trigger each hook once; `/hooks` shows the
   dispatcher, not the organization's own hooks.
