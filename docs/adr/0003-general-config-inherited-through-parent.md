# 0003 – General config inherited through `parent/`

- **Status:** accepted
- **Date:** 2026-12-18

## Context

Several organizations (e.g. a group of companies) want to share rules, skills, project types, hooks, deny/ask rules
and data-privacy files, and add their own on top. The organization layer is resolved per project from the cb
organization config (ADR 0002).

cb selects and fetches exactly one organization config per run: the one whose pattern in `.cb-custom-config` matches
the project's git remote (`bin/cb`). A shared config that no project matches directly is never fetched, and the
fetch is a shallow clone without submodules (`bin/include/update-cb-custom-home.sh`). common-build itself must not
be changed for this.

## Decision

- A general config is a git repository with the same layout as an organization config (`agentic/`, `conf/`).
- The organization fetches it itself: its own `bin/cb-custom.sh`/`.bat` calls `bin/agentic-parent-update.sh`/`.bat`
  with the general config's git URL in the lifecycle hook `custom-config-update-end`. The helper clones it into
  `$CB_CUSTOM_RUNTIME_CONFIG_PATH/parent/`, swaps the copy in only after a successful fetch and never fails the
  caller.
- The hooks pick up `parent/agentic` and `parent/conf` by convention, without a config file. The general layer
  comes before the organization: rules and hooks first, project-type lists and word lists combined; the
  organization wins on skill names and on the data-privacy key. The setup adds `parent/agentic/permissions.txt` to
  the deny/ask union.
- Only one level: a `parent/` folder inside the general config is ignored.
- The deny/ask union counts only the version of each cb config that cb currently uses (the newest `<date>.tsp`, else
  `version=` in `lastCheck.properties`); cb keeps older versions on disk.

## Consequences

- No change to common-build; the organization decides whether and which general config it inherits.
- The general config is only as fresh as the organization's last update check; offline, the last copy is used.
- An organization without the `cb-custom` call simply has no general layer.
- One level keeps the order and the conflicts predictable; deeper hierarchies would need a new decision.
- The fetch uses the user's git credentials; the general config's `conf/custom-data-protection-key.txt` is only safe
  in a repository with restricted access.
