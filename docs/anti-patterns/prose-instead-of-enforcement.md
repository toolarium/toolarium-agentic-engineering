# Prose instead of enforcement

- **Status:** adopted
- **Applies to:** generic, claude-code
- **Last verified:** 2026-12-08 (Claude Code 2.1.310)

## Symptoms

- Critical rules exist only as text: "NEVER push", "IMPORTANT: don't touch .env", "always run the tests".
- The same rule is repeated in several places, each time louder, after it was broken.
- Nobody can say what happens if the agent ignores the rule — because nothing happens.
- Rules are broken occasionally and it is discovered afterwards, in review or production.

## Why it happens

- **Writing is the fastest fix.** Adding a sentence takes seconds; configuring a permission rule or a hook takes
  thought.
- **Instructions usually work.** The agent follows them most of the time, so the gap shows only on the rare
  occasion that matters.
- **Unknown mechanisms.** The team doesn't know which harness layer could enforce the rule, or that it exists.
- **No distinction** between guidance (how to work) and must-hold rules (what must never or always happen).

## How to detect

- For every rule in the instruction files, ask: *what stops the agent if it ignores this?* If the answer is
  "nothing" and the rule matters, it's prose instead of enforcement.
- Capital letters, exclamation marks and words like NEVER, ALWAYS, IMPORTANT in instruction files.
- Rules that were broken before and only got reworded afterwards.

## How to avoid

- Separate guidance from must-hold rules; enforce the latter at the lowest layer that can express them:
  permission rule → hook → sandbox → CI — [Enforce must-hold rules in the harness](../practices/enforce-rules-in-the-harness.md).
- Combine layers for critical rules; text matching alone is not a security boundary —
  [Permissions and sandboxing](../harness/permissions.md).
- Keep one line in the instruction file that names the rule and where it is enforced —
  [Overloaded instruction file](overloaded-instruction-file.md).
- Make enforcement explain itself, so the agent can adapt instead of retrying.

## Example from this repository

The rule *"every override is recorded in the Overrides table"* was first only written into the instruction file.
Asked what would happen if the agent changed `settings.json` without recording it, the honest answer was: nothing.
It was then enforced by the `check-override-recorded.sh` hook, which blocks a relaxed `settings.json` until a dated
Overrides entry exists.

Other rules here are enforced from the start: "never commit or push" and "never read or write credentials" by deny
rules (plus a shell-command hook for credentials), "no question dialogs" by denying the dialog tool — each stated in
one line of text, enforced by the harness.

## Related

- Principles: [Enforce deterministically where possible](../principles/enforce-deterministically.md), [Least privilege and reversibility](../principles/least-privilege-and-reversibility.md)
- Practices: [Enforce must-hold rules in the harness](../practices/enforce-rules-in-the-harness.md), [Keep the instruction file lean](../practices/keep-instruction-file-lean.md)
- Patterns: [Layered verification gates](../patterns/layered-verification-gates.md)
- Harness: [Hooks](../harness/hooks.md), [Permissions and sandboxing](../harness/permissions.md)
