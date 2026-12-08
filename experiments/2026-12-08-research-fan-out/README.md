# Experiment: research fan-out with three parallel subagents

- **Date:** 2026-12-08
- **Setup:** Claude Code 2.1.310, main session on Opus 5.5, three built-in read-only `Explore` subagents in the
  background, started in one step
- **Validates:** [Research fan-out with subagents](../../docs/patterns/research-fan-out.md)

## Goal

Check whether a question split into independent parts and researched by parallel subagents gives a correct, mergeable
answer, and measure time and context compared to running the parts one after another.

## What was done

Question: *are the links between principles, practices and patterns consistent in both directions?*
Split into three independent parts, each with a self-contained brief and a fixed table format:

| Part | Scope |
|---|---|
| A | `docs/practices/*.md` — principles referenced, files linked |
| B | `docs/principles/*.md` — practices, patterns, principles linked |
| C | `docs/patterns/*.md` — references and links, plus a search for links *to* patterns |

The main session merged the three tables and spot-checked the decisive claims with `grep`.

## Results

| Measure | A | B | C | Total |
|---|---|---|---|---|
| Tokens in the subagent's own context | ~28,200 | ~26,900 | ~28,000 | ~83,100 |
| Tool calls | 10 | 7 | 8 | 25 |
| Duration | 23.5 s | 20.0 s | 18.0 s | **23.5 s wall-clock** (61.4 s if sequential) |

- Returned to the main session: about 5,500 characters in total (≈ 1,400 tokens, estimated) — roughly **1 : 60**
  of what the subagents consumed.
- Parallel execution took the time of the slowest part: about **2.6× faster** than running the three in sequence.
- Quality: all spot-checked claims were correct (no practice or principle links a pattern; principles 7–9 link no
  practice; only three practices link principle files; `test-templates-in-own-repo.md` links `dogfooding.md` twice).
- The uniform table format made merging straightforward; each subagent independently flagged the missing reverse
  links it could see from its side.

Findings about the repository (the actual answer):

- Links mostly go one way: practices and patterns reference principles by number through ADR 0001, but principle
  files link back to only some practices, and no practice or principle links a pattern.
- Principles 7, 8 and 9 have practices (`date-and-verify-…`, `shared-instructions-…`, `test-templates-…`), but their
  principle files don't link them.
- Pattern *layered-verification-gates* calls principle 1 "humans own the final decision" instead of its title.

## Conclusion

The fan-out worked as described: independent parts, self-contained briefs and a fixed return format produced
correct, directly mergeable results, 2.6× faster than sequential, with the main context receiving about 1/60 of the
material read. Total token cost is the sum of all subagents (~83,100) — the pattern saves time and main-context
space, not tokens.

Limits: one run, one question type; token counts as reported by Claude Code; returned size estimated from the
character count.
