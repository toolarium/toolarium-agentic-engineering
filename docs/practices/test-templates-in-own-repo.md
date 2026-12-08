# Test templates in your own repo first

- **Status:** adopted
- **Applies to:** generic, claude-code
- **Last verified:** 2026-12-08 (Claude Code 2.1.310)

## Context

Templates — instruction files, settings, hooks, setup scripts — are copied into many projects. A mistake in a
template doesn't stay in one place; it spreads to every project that adopts it, and it surfaces where nobody
expects it: a hook that silently lets everything through, a settings file that blocks normal work, a script that
fails on another operating system. Templates that were only written, never run, are guesses.

## Practice

- **Use it here before you publish it.** Every template runs in this repository's own setup first, where possible
  as the very file others will copy (reference it, don't duplicate it).
- **Test it automatically.** Each script and hook gets a test script with passing, failing and edge cases
  (quotes, backslashes, CRLF, Windows paths, invalid input), run in CI on every supported platform.
- **Test the delivered form.** Verify what users actually receive — the release archive and its installation —
  not only the source files.
- **Fix the template, not just the instance.** When using a template here reveals a problem, correct the template
  and its documentation in the same change.
- **Be explicit about gaps.** Where a template can't be used in this repository, say so and rely on its tests.

## Rationale

Implements [ADR 0001](../adr/0001-scope-and-principles.md) principle 9 (dogfooding) and supports principles 2
(verification over trust) and 7 (evidence over opinion).

- Real use exposes friction and failure modes that review doesn't — see [Dogfooding](../principles/dogfooding.md).
- Automated tests on all platforms catch the platform-specific failures that dominate script templates.
- Testing the delivered archive catches packaging errors (missing or extra files, wrong folder names).

**Evidence in this repository:**

- The credential and override hooks are not copies: this repository's `.claude/settings.json` references the very
  files in `templates/claude-code/hooks/`. The credential hook blocked the agent's own test command the moment it
  was active.
- Testing found real template bugs before release: Windows paths were not recognized by the doc-header hook; the
  stop hook produced invalid JSON for commands containing quotes; a test scenario itself was wrong and was fixed
  instead of the code.
- `test/bin/` covers the setup (Bash and PowerShell variants) and all hooks; the
  [test workflow](../../.github/workflows/agentic-test.yml) runs them on Linux, macOS and Windows; the
  [release workflow](../../.github/workflows/agentic-release.yml) installs from the built archive before publishing.
- Gap: this repository has no build, so the lint and stop-tests hook templates aren't used here — they are covered
  by their tests only.

## Example

Reference the template instead of copying it into your own setup (`.claude/settings.json`):

```json
{
  "type": "command",
  "command": "bash \"${CLAUDE_PROJECT_DIR}/templates/claude-code/hooks/block-credential-access.sh\""
}
```

A test case per behavior, including the unpleasant inputs:

```bash
assert "deny: Windows path" "commandInput 'type C:\\Users\\someone\\.ssh\\config' | bash \"\$hook\" | grep -q deny"
assert "allow: example env file" "[ -z \"\$(commandInput 'cat .env.example' | bash \"\$hook\")\" ]"
assert "output is valid JSON" "isValidJson \"\$TMPDIR/out.json\""
```

## Anti-patterns

- **Write-only templates** — published without ever having run.
- **Copy drift** — the repository uses a private copy that diverges from the published template.
- **Happy-path tests** — only the normal case is tested; quotes, paths and platforms break in the field.
- **Source-only testing** — the files are tested, the delivered archive is not.
- **Local fixes** — the problem is fixed in the own setup but not in the template.

## Related

- [Plan → implement → verify](plan-implement-verify.md), [Date and verify tool-specific claims](date-and-verify-tool-specific-claims.md)
- [Templates](../../templates/claude-code/), [tests](../../test/bin/)
- Principles: [Dogfooding](../principles/dogfooding.md), [Verification over trust](../principles/verification-over-trust.md), [Evidence over opinion](../principles/evidence-over-opinion.md)
