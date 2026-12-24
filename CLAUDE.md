# CLAUDE.md

@AGENTS.md

## Claude Code

- Create practices with `/new-practice <title>` (skill in `.claude/skills/new-practice/`).
- The boundaries in AGENTS.md are enforced in [.claude/settings.json](.claude/settings.json): deny rules for
  `git commit`/`git push`/`git stash` and credentials (read and edit), `auto` and `bypassPermissions` modes disabled,
  no agent attribution in commits and pull requests (`attribution` empty), and hooks —
  credential check and git commit/push/stash check on shell commands, doc-header check and override check after edits.
- The `AskUserQuestion` tool is denied in `.claude/settings.json`; ask in the chat instead (see Collaboration).
- Overrides go into the Overrides table in AGENTS.md; the override hook requires an entry there when
  `.claude/settings.json` relaxes a rule.
