# Permissions and sandboxing

- **Status:** adopted
- **Applies to:** generic (with Claude Code mapping)
- **Last verified:** 2026-12-08 (Claude Code 2.1.310)

## Definition

**Permissions** decide, per tool call, whether the agent may act without asking, must ask a human, or is refused.
**Sandboxing** limits what an executed command can physically reach (filesystem, network) at the operating-system
level — regardless of what the permission layer decided.

They are complementary: permissions judge the *request*, the sandbox bounds the *execution*. A prompt injection
or a rule gap can get past permissions; it cannot get past a correctly configured sandbox.

## Generic model

| Decision | Meaning | Typical use |
|---|---|---|
| **allow** | Runs without a prompt | Read-only and routine, reversible actions (run tests, read files, local edits) |
| **ask** | A human approves each time | Outward-facing or hard-to-reverse actions (deploy, send, install) |
| **deny** | Never runs | Secrets, destructive commands, out-of-scope systems, version-control writes (commit, push, stash) |

Version control stays in human hands: the agent never commits, pushes or stashes — it proposes a commit message, the human
reviews the change and commits. The human is also the only author: commit messages and pull requests carry no
`Co-Authored-By` or other agent attribution (in Claude Code: `"attribution": {"commit": "", "pr": ""}`).

**Credentials and the home directory:**

- **Credentials are never read or written by the agent** — SSH/GPG keys, cloud and CLI tokens, package-registry
  credentials, OS credential stores, `.env` files, private keys. Deny both reading and editing, on every OS.
- **Everything outside the project is asked.** The home directory is not part of the agent's workspace; each read
  outside the project needs the human's approval. Additional directories a project needs are added explicitly and
  confirmed by the human — never granted silently.
- **Close the shell gap.** File-tool rules don't cover every shell command; add the sandbox (Linux/macOS) and a
  pre-execution check on shell commands (needed on native Windows, which has no sandbox).

Principles ([ADR 0001](../adr/0001-scope-and-principles.md), principle 5):

- **Least privilege** — start restrictive, open up based on observed need.
- **Deny wins** — a deny anywhere must not be overridable by an allow elsewhere.
- **Gate by reversibility, not by tool.** `git status` and `git push --force` are the same tool with very
  different risk.
- **Command-text matching is not a security boundary.** Shell commands can be spelled many ways (paths, `sh -c`,
  aliases). Use rules for convenience and intent; use the sandbox for hard guarantees.

## Mapping to Claude Code

### Permission modes

| Mode | Behavior |
|---|---|
| `default` (Manual) | Prompts before most edits, shell commands and network requests |
| `acceptEdits` | Auto-accepts file edits and common filesystem commands in the working directories |
| `plan` | Explore and plan only; no edits to source files |
| `auto` | No routine prompts; a background classifier checks actions against the user's request |
| `dontAsk` | Auto-denies everything that would prompt; only pre-allowed actions run |
| `bypassPermissions` | Skips prompts (except a small set of protected actions) — only in isolated containers/VMs |

Lock modes down via `permissions.disableBypassPermissionsMode` / `permissions.disableAutoMode` set to
`"disable"`, typically in managed settings. Only `default` and `plan` always ask before reading outside the working
directories — `auto` lets a classifier decide, `bypassPermissions` skips the check — so disabling both makes
"outside the project is always asked" hold.

Working directories: file tools read freely inside the working directories and ask outside them — asking in the
chat and approving the prompt is enough for a one-off read. To avoid repeated prompts, add directories
with `/add-dir` (for the session) or `permissions.additionalDirectories` in project settings (applied only after
the user accepts the workspace trust dialog, which lists them).

### Rules

```json
{
  "permissions": {
    "allow": ["Bash(npm run test *)", "Bash(git status)", "WebFetch(domain:code.claude.com)"],
    "ask":   ["Bash(npm install *)"],
    "deny":  ["Bash(git commit *)", "Bash(git push *)", "Read(./.env)", "Read(./secrets/**)", "Bash(curl *)"]
  }
}
```

- **Evaluation order:** deny → ask → allow; the first match in that order decides. Specificity does not matter —
  a broad deny beats a narrow allow.
- **Scopes merge:** rules from managed, user, project, local settings and CLI arguments are combined; a deny at
  any level cannot be overridden by an allow at another.
- **`Read`/`Edit` deny rules** apply to built-in file tools and, best-effort, to recognized shell file commands
  and redirects. A `.claudeignore` file has no effect — use `Read` deny rules.
- **Bash rule limits:** a deny rule does not match the same program invoked by path or inside `sh -c`; pair it
  with the sandbox when the restriction must hold.
- **Hooks don't bypass rules:** a `PreToolUse` hook returning `allow` cannot override a matching deny or ask rule.

### Credential protection

Deny rules for both `Read` and `Edit` on credential paths — see
[templates/claude-code/settings.json](../../templates/claude-code/settings.json) for the full Linux/macOS/Windows list.
Path anchors: `~/` = home directory, `//` = filesystem root (`//**/.env` matches on every drive; Windows paths are
normalized to `/c/Users/...`). Deny rules also block symlinks pointing to a denied file. Pair them with the
[block-credential-access.sh](../../templates/claude-code/hooks/block-credential-access.sh) `PreToolUse` hook for
shell commands. Put the rules in `~/.claude/settings.json` (or managed settings) to protect every project, not only
those that ship them.

### Sandboxing

- OS-level filesystem and network isolation for Bash, PowerShell and Monitor commands and their child processes.
- Platforms: macOS, Linux and WSL2 — **not native Windows**, where commands run unsandboxed.
- Off by default. Default read access is the whole machine, **including credential files** — deny them explicitly
  (`sandbox.filesystem.denyRead`, or `Read` deny rules, which are merged in).
- `sandbox.allowUnsandboxedCommands: false` disables the unsandboxed retry (strict mode).
- Permission rule paths and `WebFetch(domain:…)` rules are merged into the sandbox configuration.
- `sandbox.autoAllowBashIfSandboxed: true` lets sandboxed commands run without prompting — the sandbox boundary
  replaces the per-command prompt.

Sources: <https://code.claude.com/docs/en/permissions>, <https://code.claude.com/docs/en/sandboxing>.

## Anti-patterns

- **Prompt fatigue** — too many asks train humans to click "yes" blindly; allow the routine, ask for what matters.
- **`bypassPermissions` on a workstation** — gives the agent full access to your machine, credentials and network.
- **Relying on deny rules alone** for secrets or network egress — combine with the sandbox.
- **Personal allowances committed to the project** — keep them in `.claude/settings.local.json`.
