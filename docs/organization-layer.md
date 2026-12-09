# Organization layer

An organization adds its own rules, permissions, guidelines and project types on top of this repository — without
forking it. The setup combines three layers; each layer only adds to the one below and never weakens it:

| Layer | Contains | Lives in |
|---|---|---|
| 1. toolarium-agentic-engineering | generic rules, permissions, hooks, guideline skills, project-type lists | this repository, installed by `cb --install agentic-engineering` |
| 2. Organization | organization rules, additional deny/ask rules, organization skills, project-type lists | the `agentic/` folder of the organization's cb organization config |
| 3. Project | `AGENTS.md` / `CLAUDE.md`, project settings, Overrides | the project repository |

## Layout of the `agentic/` folder

In the organization config repository (the repository `CB_CUSTOM_CONFIG` points to):

```
agentic/
  rules.md              ← always loaded: short organization rules (keep it lean)
  permissions.txt       ← additional rules, one per line: deny <rule> | ask <rule>
  skills/
    <name>/SKILL.md     ← organization guidelines, loaded only when the task needs them
  project-types/
    <type>.txt          ← skills relevant for a project type; "include <type>" reuses a list
  hooks.json            ← organization hooks, same format as "hooks" in settings.json
  hooks/                ← the organization's hook scripts (any name)
```

All parts are optional. Next to `agentic/`, the organization's `conf/` folder can hold the data-privacy files
`custom-data-protection-words.txt` (protected words) and `custom-data-protection-key.txt` (shared token key); see
[Data privacy](../README.md#data-privacy).

- **`rules.md`** is imported into `~/.claude/CLAUDE.md` after the base rules and loaded in every session — keep it to
  the few rules that must always be present.
- **`permissions.txt`** may only contain `deny` and `ask` rules; other lines are ignored with a warning. An
  organization can tighten the base, never loosen it.
- **`skills/`** are installed into `~/.claude/skills/`. Write a precise `description` (what the skill covers and
  *when* to use it): only the description is loaded up front, the body when the task matches. Prefix skill names
  with the organization (e.g. `acme-event-client`) to avoid collisions.
- **`project-types/<type>.txt`** adds the organization's skills to a project type. The organization list is combined
  with the base list `project-types/<type>.txt`; `include <type>` reuses another type's list (for example
  `quarkus-database` includes `quarkus`).

- **`hooks.json`** registers the organization's hooks in `~/.claude/settings.json`. Commands must reference their
  scripts through `${AGENTIC_ORGANIZATION_DIR}`, which the setup replaces with the organization folder; hook groups
  without it are skipped with a warning. On every run, the hooks of the previous organization version are removed
  and the current ones added — no duplicates. The PowerShell setup (Windows without Git Bash) registers organization
  hooks too; set Claude Code's `"shell": "powershell"` on a hook that must run without Bash.

Example `agentic/hooks.json`:

```json
{
  "PreToolUse": [
    {
      "matcher": "Read",
      "hooks": [
        { "type": "command", "command": "bash \"${AGENTIC_ORGANIZATION_DIR}/hooks/data-privacy-pre-tool-use.sh\"" }
      ]
    }
  ]
}
```

Organization hooks should honor the project opt-out (`hooks=off` in `.toolarium-agentic-engineering` together with an
Overrides row) themselves — see `optedOut()` in the toolarium hooks for a ready-made check.

Example `agentic/project-types/quarkus.txt`:

```
# organization skills for Quarkus services
acme-event-client
acme-permission-client
acme-quarkus-application-properties
```

## How the layers are activated

1. `cb --install agentic-engineering` installs layer 1 and runs the setup.
2. The setup finds the organization layer at `$CB_CUSTOM_RUNTIME_CONFIG_PATH/agentic` (set by cb for the active
   organization config version); without cb, pass it explicitly: `bin/agentic-setup.sh --organization <dir>`.
3. When cb updates the organization config, the organization re-runs the setup from its own `bin/cb-custom.sh`
   (lifecycle hook `custom-config-update-end`), so new organization rules and skills arrive automatically. A function
   plus one line in the hook dispatcher of `cb-custom.sh` (Windows: the same in `cb-custom.bat`, calling
   `bin\agentic-setup.bat`):

```bash
customAgenticSetup() {
	agenticSetup="$CB_HOME/current/agentic-engineering/bin/agentic-setup.sh"
	[ -f "$agenticSetup" ] && [ -d "$CB_CUSTOM_RUNTIME_CONFIG_PATH/agentic" ] \
		&& bash "$agenticSetup" --organization "$CB_CUSTOM_RUNTIME_CONFIG_PATH/agentic"
	return 0
}

# in the dispatcher (case "$1" in ...):
	custom-config-update-end) shift; customAgenticSetup "$@"; return 0;;
```

   Not yet verified against a live cb run: whether `CB_CUSTOM_RUNTIME_CONFIG_PATH` already points to the new version
   when `custom-config-update-end` fires.

At the start of every session, the `project-type-context` hook reads `projectType` from the project's
`gradle.properties` and adds only the names of the relevant skills of both layers to the context — a few hundred
tokens instead of the full guidelines.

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
| a script that writes project `CLAUDE.md` files, plugin registration | not needed any more — skills are installed by the setup, project types are added by the hook without changing project files |
| hooks registered manually in `~/.claude/settings.json` (e.g. data-privacy hooks) | `hooks.json` plus the scripts in `hooks/`, referenced through `${AGENTIC_ORGANIZATION_DIR}` |

## Testing organization hooks

1. **Registration** — run the setup against a test Claude folder and check `settings.json`. Without cb, pass the
   `agentic/` folder of your organization config project explicitly (with cb it is found automatically):
   `bin/agentic-setup.sh --claude-dir /tmp/claude-test --organization /path/to/acme-config/agentic`.
2. **Behaviour** — test each hook script by feeding it the hook input JSON on stdin and checking its output and exit
   code, as `test/bin/agentic-hooks-test` does for the toolarium hooks.
3. **Live** — start Claude Code in a test project, check the registered hooks with `/hooks` and trigger each once.
