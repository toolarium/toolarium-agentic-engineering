# Claude Code templates

Starter files for a project's Claude Code setup. Copy what you need into your project and replace the placeholders.

- **Last verified:** 2026-12-08 (Claude Code 2.1.310)

| Template | Copy to | Implements |
|---|---|---|
| [CLAUDE.md](CLAUDE.md) | `CLAUDE.md` | [Keep the instruction file lean](../../docs/practices/keep-instruction-file-lean.md) |
| [settings.json](settings.json) | `.claude/settings.json` | [Enforce must-hold rules in the harness](../../docs/practices/enforce-rules-in-the-harness.md) |
| [hooks/block-credential-access.sh](hooks/block-credential-access.sh) | `.claude/hooks/` | [Enforce must-hold rules in the harness](../../docs/practices/enforce-rules-in-the-harness.md) |
| [hooks/check-override-recorded.sh](hooks/check-override-recorded.sh) | `.claude/hooks/` | [Enforce must-hold rules in the harness](../../docs/practices/enforce-rules-in-the-harness.md) (record overrides) |
| [hooks/lint-edited-file.sh](hooks/lint-edited-file.sh) | `.claude/hooks/` | [Give the agent fast, precise feedback](../../docs/practices/fast-precise-feedback.md) |
| [hooks/stop-require-tests.sh](hooks/stop-require-tests.sh) | `.claude/hooks/` | [Plan → implement → verify](../../docs/practices/plan-implement-verify.md) |
| [agents/researcher.md](agents/researcher.md) | `.claude/agents/` | [Delegate noisy work to subagents](../../docs/practices/delegate-noisy-work-to-subagents.md) |
| [user-setup/agents/reviewer.md](../../user-setup/agents/reviewer.md) | installed into `~/.claude/agents/` by the setup; copy to `.claude/agents/` only to change it for a project | [Writer–reviewer loop](../../docs/patterns/writer-reviewer-loop.md), [Human roles and agent support](../../docs/practices/human-roles-and-agent-support.md) |

## settings.json

- **env:** `LINT_COMMAND`, `LINT_EXTENSIONS` configure the lint hook. Add `TEST_COMMAND` only to override the
  default test command (`cb test -q` when the toolarium common-build wrapper `cb` is installed, else `./gradlew test -q`).
- **allow:** read-only git and the project's build/test/lint commands — adapt to your toolchain.
- **ask:** `git stash` (Bash and PowerShell) — it changes the working tree, so the user confirms each time.
- **attribution:** `commit` and `pr` empty — no `Co-Authored-By` or other Claude attribution; the user is the only author.
- **deny:** `git commit` and `git push` (Bash and PowerShell) — Claude never commits or pushes, the human does;
  and **reading and editing credentials** on Linux, macOS and Windows: SSH and GPG keys,
  cloud CLIs (AWS, Azure, gcloud), `gh`, Kubernetes, Docker, git/npm/pypi/Gradle/Maven credentials, password store,
  macOS Keychain, Windows Credential Manager/DPAPI, `.env` files, `secrets/` and private key files anywhere.
- **Modes:** `bypassPermissions` and `auto` are disabled, so every read outside the project is asked. To let Claude
  read an outside folder, just ask for it in the chat and approve the permission prompt. `/add-dir` (per session)
  or `additionalDirectories` (per project, confirmed via the trust dialog) only save repeated prompts.
- **Sandbox:** enabled. Shell commands may write only to the project, the temp folder and the build caches
  `~/.gradle` and `~/.m2` (`allowWrite`); each new network domain is asked once. Permission deny rules are merged
  into the sandbox. Linux, macOS and WSL2 only — on native Windows commands run unsandboxed, so the deny rules and
  the credential hook are the protection there. On Linux/WSL2 the cache folders must exist before the first run.
- **hooks:** lint the edited file after every edit; run the tests before Claude finishes.
- Personal additions belong in `.claude/settings.local.json` (git-ignored), not in the shared file.

## Hooks

Bash scripts (`.sh`), no `jq`; they run in Git Bash on Windows and on Linux/macOS. Style: [Bash script conventions](../../docs/conventions/bash-scripts.md).

- **block-credential-access.sh** (`PreToolUse`, `Bash|PowerShell|Monitor`): denies shell commands that reference
  credential or key files — reading and writing. Closes the gap where Read/Edit rules only cover recognized shell
  commands and native Windows has no sandbox. Text matching: a safety net, not a security boundary.
- **check-override-recorded.sh** (`PostToolUse`, `Edit|Write`): when `.claude/settings.json` relaxes a rule
  compared to the last commit (deny/ask removed, allow or additional directory added, auto/bypass re-enabled,
  sandbox off), requires a new dated row in the *Overrides* table of `AGENTS.md` or `CLAUDE.md`. Tightening needs no entry.
  Expects one rule per line; needs git.
- **lint-edited-file.sh** (`PostToolUse`, `Edit|Write`): runs `LINT_COMMAND <file>` for files with a matching
  extension; on a non-zero exit the last 30 output lines are fed back to Claude.
- **stop-require-tests.sh** (`Stop`): runs the tests (`TEST_COMMAND`, else `cb test -q`, else `./gradlew test -q`) when the working tree has changes; on failure Claude must
  continue and fix them. If tests still fail on that forced continuation (`stop_hook_active`), Claude may stop and
  the user is warned — the hook never loops on a failure Claude can't fix.

All hooks were tested with passing, failing and quote/backslash-containing input (valid JSON in all cases); the
credential hook against 21 credential commands (Linux, macOS, Windows paths; read and write) and 9 harmless ones.
