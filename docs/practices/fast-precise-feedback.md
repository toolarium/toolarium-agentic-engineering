# Give the agent fast, precise feedback

- **Status:** adopted
- **Applies to:** generic, claude-code
- **Last verified:** 2026-12-08 (Claude Code 2.1.310)

## Context

An agent improves its work only through what it observes: compiler errors, test results, linter findings, hook
messages. When that feedback is slow, it checks rarely; when it is vague, it guesses; when it is noisy, it floods
the context and buries the one line that matters. The quality of the feedback loop sets the ceiling for what the
agent can fix on its own.

## Practice

Make every feedback signal:

- **Fast** — seconds, not minutes. Offer targeted checks (one test, one file, one module) next to the full suite.
- **Precise** — file, line, what is wrong and, where possible, how to fix it.
- **Concise** — failures only; quiet modes, filtered output, no full logs on success.
- **Deterministic** — no flaky tests or environment-dependent results; a signal the agent can't trust is noise.
- **Easy to find** — the exact commands for build, test, single test and lint are in the instruction file.
- **Automatic where possible** — run the cheap checks (formatter, linter on the edited file) automatically after
  each edit; gate completion on the expensive ones (full test suite).

## Rationale

Implements [ADR 0001](../adr/0001-scope-and-principles.md) principle 2 (verification over trust) and supports
principle 4 (context is a scarce resource).

- The agent loop self-corrects only on observed results; errors fed back are information, not the end of the loop
  ([agent loop](../harness/agent-loop.md#properties-that-matter)).
- Tool output is context: noisy output shortens the useful life of a session. Claude Code even warns on MCP
  results above 10,000 tokens and moves larger ones out of the conversation
  ([tools and MCP](../harness/tools-and-mcp.md#context-cost)).
- A blocking hook without a reason leaves the agent guessing ([hooks](../harness/hooks.md#design-guidelines)).

**Evidence in this repository:** the header-check hook does not just fail — it lists every problem and points to
the template, e.g. `zz-hook-test.md: header incomplete - Status must be one of: draft, proposed, adopted,
deprecated; missing '- **Applies to:**' line …`. One round-trip is enough for the agent to fix the file.

## Example

Commands in the instruction file — full and targeted, quiet by default:

```markdown
## Commands
- Build: `./gradlew build -q`
- Compile check only: `cb -x test -x javadoc -x htmlDependencyReport -x checkstyleMain -x checkstyleTest`
  (toolarium common-build: skips tests, docs and reports — seconds instead of minutes;
  with `src/integration/java` append `-x integration -x checkstyleIntegration`)
- All tests: `./gradlew test -q` · One test: `./gradlew test -q --tests <Class>`
- Lint one file: `npx eslint <file>`
```

Precise vs. vague feedback:

| Vague | Precise |
|---|---|
| `Error: validation failed` | `src/api/user.ts:42: field 'email' missing in CreateUserRequest schema` |
| `Build failed` + 3,000 log lines | The first compiler error with file and line |
| `Hook blocked the action` | `Edits in gen/ are denied — change schema/*.proto and run ./gradlew generate` |

**In Claude Code:**

- `PostToolUse` hook on `Edit|Write` running the formatter or linter **on the edited file only**; on findings,
  return `{"decision": "block", "reason": "<findings>"}` so they are fed back to Claude.
- `Stop` hook that runs the test suite and blocks finishing while tests fail.
- Keep hooks fast — they run on every matching event ([hooks](../harness/hooks.md)).

## Anti-patterns

- **Full suite only** — every check takes minutes, so the agent checks rarely or not at all.
- **Log floods** — full build logs and passing tests in the output, burying the failure.
- **Flaky tests** — the agent "fixes" code that was never broken, or learns to ignore failures.
- **Unknown commands** — the agent guesses how to build or test, or runs the wrong thing.
- **Silent tools** — scripts and hooks that fail without saying why.

## Related

- [Plan → implement → verify](plan-implement-verify.md) — feedback is what makes verification possible
- [Enforce must-hold rules in the harness](enforce-rules-in-the-harness.md) — blocks must explain themselves
- [Agent loop](../harness/agent-loop.md), [Hooks](../harness/hooks.md)
- Principles: [Verification over trust](../principles/verification-over-trust.md), [Context is a scarce resource](../principles/context-is-a-scarce-resource.md)
- Patterns: [Layered verification gates](../patterns/layered-verification-gates.md)
