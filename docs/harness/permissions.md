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
| **ask** | A human approves each time | Outward-facing or hard-to-reverse actions (push, deploy, send) |
| **deny** | Never runs | Secrets, destructive commands, out-of-scope systems |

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
`"disable"`, typically in managed settings.

### Rules

```json
{
  "permissions": {
    "allow": ["Bash(npm run test *)", "Bash(git status)", "WebFetch(domain:code.claude.com)"],
    "ask":   ["Bash(git push *)"],
    "deny":  ["Read(./.env)", "Read(./secrets/**)", "Bash(curl *)"]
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

### Sandboxing

- OS-level filesystem and network isolation for Bash, PowerShell and Monitor commands and their child processes.
- Permission rule paths and `WebFetch(domain:…)` rules are merged into the sandbox configuration.
- `sandbox.autoAllowBashIfSandboxed: true` lets sandboxed commands run without prompting — the sandbox boundary
  replaces the per-command prompt.

Sources: <https://code.claude.com/docs/en/permissions>, <https://code.claude.com/docs/en/sandboxing>.

## Anti-patterns

- **Prompt fatigue** — too many asks train humans to click "yes" blindly; allow the routine, ask for what matters.
- **`bypassPermissions` on a workstation** — gives the agent full access to your machine, credentials and network.
- **Relying on deny rules alone** for secrets or network egress — combine with the sandbox.
- **Personal allowances committed to the project** — keep them in `.claude/settings.local.json`.
