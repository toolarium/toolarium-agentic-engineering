# Experiment: writer–reviewer loop on the Windows setup script

- **Date:** 2026-12-08
- **Setup:** Claude Code 2.1.310; writer = main session (Opus 5.5); reviewer = a fresh, read-only built-in `Explore`
  subagent per round, without the writer's conversation
- **Validates:** [Writer–reviewer loop](../../docs/patterns/writer-reviewer-loop.md)

## Goal

Check whether an independent machine reviewer finds real problems the writer missed, how many of its findings are
valid, and whether a bounded loop (two rounds) converges.

## What was done

Subject: `bin/agentic-setup.ps1` (+ `bin/agentic-setup.bat`), the Windows fallback written by the main session,
which must behave like `bin/agentic-setup.sh` except for hooks. The writer's own tests passed (25 checks).

- **Round 1:** the reviewer got the requirement (same result as the `.sh`, list of what "same" means), the files to
  review and the reference files, and returned findings with location, problem, reason and severity.
- **Writer:** verified every finding itself before acting, fixed the confirmed ones, added tests, accepted and
  documented some differences.
- **Round 2:** a new reviewer verified the fixes and looked for new problems. Round limit: 2.

## Results

| | Round 1 | Round 2 |
|---|---|---|
| Findings | 11 (1 major, 10 minor) | 6/6 fixes verified ok; 4 new (1 major, 3 minor) |
| Confirmed and fixed | 7 | 4 |
| Accepted and documented | 3 (PowerShell JSON parser leniency, number/escape normalization, an edge case in rule parsing) | 0 |
| False positives | 1 (an empty `hooks` object — the `.sh` adds it too) | 0 |
| Reviewer tokens / duration | ~54,100 / 209 s | ~50,300 / 204 s |

- **Major findings:** round 1 — settings with a wrong type (e.g. `"permissions": "x"`) were reported as success
  without applying any rule; round 2 — **a bug in the reference `.sh` itself**: with an empty rule list it exited
  before writing `CLAUDE.md`.
- **Precision:** 10 of 11 round-1 findings were valid (1 false positive); all 4 round-2 findings were valid.
- **Tests** grew from 26 → 36 (Bash) and 25 → 35 (PowerShell); all pass.
- The loop converged in two rounds; no open findings remain apart from the documented, accepted differences.

## Conclusion

The independent reviewer found real defects that the writer's own tests had missed — including one in the code the
writer considered the reference. Verifying each finding before fixing was necessary: one finding was a false
positive. The structured format (location, reason, severity, "checked / not checked") made each finding quick to
verify, and the round limit kept the loop bounded.

Limits: one subject, two rounds, same model family for writer and reviewer (shared blind spots remain possible);
the reviewer ran read-only commands and in-memory PowerShell expressions, which made its findings concrete but also
cost time (~3.5 min per round).
