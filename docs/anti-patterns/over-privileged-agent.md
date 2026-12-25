# Over-privileged agent

- **Status:** adopted
- **Applies to:** generic, claude-code
- **Last verified:** 2026-12-08 (Claude Code 2.1.310)

## Symptoms

- The agent runs with all checks off (e.g. Claude Code's `bypassPermissions`) on a normal workstation.
- It can read the whole home folder, including SSH keys, cloud credentials and `.env` files.
- It can commit, push, deploy or send without a human decision.
- Tools and MCP servers use shared admin tokens instead of narrow, task-specific credentials.
- Read protection exists for secrets, but nothing prevents *overwriting* them.

## Why it happens

- **Prompts are annoying.** Turning permissions off removes the friction at once; the risk stays invisible.
- **Default environment.** The agent inherits the developer's account, with everything it can reach.
- **Reads feel harmless.** Protection focuses on what the agent shouldn't *see*, not on what it shouldn't *change*.
- **No threat model.** Prompt injection through fetched content or tool output isn't considered.

## How to detect

- List what the agent can do without asking: which modes are allowed, which allow rules exist, which directories
  are reachable.
- Check whether credential paths are denied for both reading **and** writing, on every operating system used.
- Check whether outward-facing actions (push, deploy, send) are denied or gated.
- Check which credentials tools and MCP servers receive.

## How to avoid

- Start restrictive and open up on observed need —
  [Least privilege and reversibility](../principles/least-privilege-and-reversibility.md).
- Deny credentials for read **and** write; gate everything outside the project; disable modes that skip checks —
  [Permissions and sandboxing](../harness/permissions.md).
- Add the sandbox where available and a shell-command check where it isn't (native Windows).
- Keep version control and releases with the human —
  [Humans own intent and accountability](../principles/humans-own-intent-and-accountability.md).
- Give tools and MCP servers the narrowest credentials — [Tools and MCP](../harness/tools-and-mcp.md).

## Example from this repository

The first credential protection here denied *reading* credential files only. The maintainer pointed out that
nothing stopped the agent from *overwriting* them; the deny list was extended to `Edit` for every credential path,
on Linux, macOS and Windows. In addition, `auto` and `bypassPermissions` are disabled so every read outside the
project is asked (except the installed skills and the agent's temp work folder), `git commit`, `git push` and `git stash` are denied, and
`PreToolUse` hooks block shell commands that name credential paths or these git commands — needed because native
Windows has no sandbox. The same rules ship in the user setup
([user-setup/permissions.txt](../../user-setup/permissions.txt)) for every project.

## Related

- Principles: [Least privilege and reversibility](../principles/least-privilege-and-reversibility.md), [Humans own intent and accountability](../principles/humans-own-intent-and-accountability.md)
- Practices: [Enforce must-hold rules in the harness](../practices/enforce-rules-in-the-harness.md)
- Harness: [Permissions and sandboxing](../harness/permissions.md), [Tools and MCP](../harness/tools-and-mcp.md)
- Anti-patterns: [Prose instead of enforcement](prose-instead-of-enforcement.md)
