# Eval: organization skill recall

- **Status:** full run done (2026-12-22): pass
- **Validates:** organization skills listed by the session-start hook instead of being installed
  ([ADR 0002](../../docs/adr/0002-organization-layer-resolved-per-project.md),
  [Organization layer](../../docs/organization-layer.md))
- **Last verified:** 2026-12-22 against Claude Code 2.1.355 docs (`claude -p`, `stream-json`, `--permission-prompts`,
  `--max-budget-usd`); not yet in a real run

## Goal

Organization and general-config skills are not installed; the `project-type-context` hook lists their names and
descriptions at session start, and Claude has to read `<folder>/<name>/SKILL.md` itself when a task needs it. This
eval measures how reliably that happens, compared with the same skills installed as normal skills:

- **Recall:** when a task touches an organization skill, how often does Claude read it?
- **Compliance:** how often does the result follow the skill's rule?
- **False reads:** how often does Claude read an organization skill for a task that needs none?

## Setup

- **Fixture project** (`fixture/project/`): a small Quarkus order service (`projectType = quarkus`).
- **Fixture skills** (`fixture/skills/`): 35 skills of a made-up organization "Acme", about the size of a real
  organization config, with descriptions of about 120 characters (within the recommended 150, so the context
  lists all of them in full). Ten contain a rule that can't be guessed (for example "money only as `AcmeMoney`"),
  so a `grep` in the changed code shows whether the skill was read and followed. The other 25 are fillers, some
  of them close distractors (logging, validation, transactions, data retention).
- **Prompts** (`prompts.txt`): 10 implicit tasks that touch a target skill in everyday words, without naming it
  or repeating its description; 3 explicit ones that name it; 5 unrelated ones.
- **Variants:**
  - **A** — our approach: a fake `cb` on `PATH` selects the fixture organization config, so the installed
    session-start hook lists the 35 skills.
  - **B** — baseline: the same skills installed natively in the run's project `.claude/skills`, no organization.
- **Run:** every prompt, variant and repetition is a headless `claude -p` run in its own copy of the project, with
  the user's normal `~/.claude` (rules, hooks, toolarium skills),
  `--allowedTools Read,Edit,Write,Glob,Grep,Skill,Agent`, `--permission-prompts none` and a cost limit per run.
  A and B alternate per prompt. The output folder must be outside any repository (no `.git`, `CLAUDE.md` or
  `AGENTS.md` in it or above), so that no project instructions or git status leak into the runs. The transcript
  (`stream-json`) and the changed project are kept per run.
- **Deliberately realistic:** the runs use the user's own rules. The generic rule "ask before reading anything
  outside the current project" affects only A, whose skills lie outside the project — that is part of what is
  measured, not a flaw of the setup.

## Scoring

`bin/evaluate-eval.sh` reads each transcript (no `jq`):

| Measure | How |
|---|---|
| read | a successful `Read` of the skill's `SKILL.md` or a successful `Skill` tool call, also by a subagent (a failed or denied call doesn't count; a `Grep` into the skill doesn't either) |
| followed | the skill's pattern (4th field of `prompts.txt`) is in the project's `src/` after the run, on a line that is no comment |
| false read | an unrelated prompt read or invoked any `acme-*` skill |
| setup | A: the session-start hook output lists every target skill with its description, not shortened and without a limit warning; B: the session's skill list has every target skill. Other runs are excluded and counted |
| end | the run ended with `success`; runs stopped by the budget or an error are excluded and counted |
| cost | `total_cost_usd` of the run |

**Decision rule** (agreed before the first run): implicit recall of A at least **80 %** and at most **10 points**
below B, over at least 25 implicit runs **in each variant**. Otherwise the approach needs to change (for example
installing organization skills per project, or a stronger instruction).

**Check in the pilot before trusting the numbers** — the scoring assumes these details of `stream-json`, taken from
the docs but not yet seen in a real run: the SessionStart `hook_response` line carries the hook output (A's setup
check); the `init` line lists the session's skills (B's setup check, otherwise `unknown`); `tool_use` blocks carry
`id` and `name`, and `tool_result` blocks `tool_use_id` and `is_error`; the `Skill` tool input is `{"skill":"<name>"}`;
the `result` line carries `subtype`, `is_error` and `total_cost_usd`. Open a few transcripts and spot-check the
diffs of runs counted as followed.

## How to run

Requires Claude Code, Git Bash on Windows, and toolarium agentic-engineering **0.6.2 or later** installed (older
versions cut off long skill lists; the script refuses to run). The dry run checks the installed hook.

```bash
# check the setup, no cost
bash evals/organization-skill-recall/bin/run-eval.sh --dry-run

# pilot: 18 prompts x 2 variants x 1 = 36 runs
bash evals/organization-skill-recall/bin/run-eval.sh --model <model>

# full run: 5 repetitions = 180 runs
bash evals/organization-skill-recall/bin/run-eval.sh --model <model> --repeat 5

# evaluate (the run prints the output folder)
bash evals/organization-skill-recall/bin/evaluate-eval.sh <output folder>
```

Options: `--variant A|B|both`, `--prompts i01,u02`, `--budget <usd per run>` (default 1.00), `--model <model>`
(fix it, so that the pilot and the full run are comparable), `--out <dir>` (default
`$TMPDIR/organization-skill-recall/<timestamp>`, outside the repository). Copy `summary.txt` into **Results**
below.

**Cost:** every run is billed to the user's account; measure the cost per run with the pilot before the full run.
The script stops when the first run or three runs in a row end without a result.
**Side effect:** each run is a new project folder, so Claude Code keeps one session folder per run under
`~/.claude/projects/`; remove them after the eval if you don't want to keep them.

The scripts are tested without calling `claude` by `test/bin/agentic-evals-test`.

## Results

### Pilot — 2026-12-22, Claude Code 2.1.310, model `opus`, agentic-engineering 0.6.2, 1 repetition (36 runs)

| Variant | Implicit recall | Explicit recall | Rule followed (all) | False reads | Cost |
|---|---|---|---|---|---|
| A — listed by the hook | 10/10 | 3/3 | 13/13 | 0/5 | 5.95 USD |
| B — installed natively | 10/10 | 3/3 | 13/13 | 0/5 | 6.29 USD |

- No run excluded; context of A 5,986 characters, all 35 skills with description.
- A reads the skill with `Read` of `<org-config>/agentic/skills/<name>/SKILL.md`; B mostly through the `Skill` tool.
- Average cost per run 0.34 USD: the full run (180 runs) costs about 60 USD.
- The first evaluation showed recall 0 % for A with 100 % followed: a scoring bug (real `tool_result` blocks start
  with `tool_use_id`, the hand-written test transcripts didn't). Fixed and covered by the tests; the stream-json
  assumptions above are confirmed by these transcripts.
- Spot-checked diffs: the rules were really applied, including details only in the skill body (`ACME-E0404`,
  `concurrentExecution = SKIP`, the `X-Acme-Trace` header).
- Not yet a decision: 10 implicit runs per variant, the rule needs 25.

### Full run — 2026-12-22, same setup, 5 repetitions (180 runs)

| Variant | Implicit recall | Explicit recall | Rule followed (all) | False reads | Cost |
|---|---|---|---|---|---|
| A — listed by the hook | 50/50 | 15/15 | 65/65 | 0/25 | 29.32 USD |
| B — installed natively | 50/50 | 15/15 | 65/65 | 0/25 | 30.05 USD |

- No run excluded. Decision rule: **pass** (A 100 %, B 100 %).
- Spot-checked diffs of later repetitions: the rules were applied in code, not only mentioned.

## Conclusion

In this setup, organization skills listed by the session-start hook are read and followed as reliably as skills
installed natively, at the same cost, without false reads. The per-project organization layer (ADR 0002) is
supported by this evidence.

Limits — what this eval does not show:
- **Ceiling effect:** both variants reached 100 %, so the eval can't tell how much margin there is. Harder cases
  could separate them: more skills (names-only fallback above the budget), vaguer prompts, longer sessions where
  the session-start context is far back, or compaction.
- One model (`opus`), one Claude Code version (2.1.310), one small project, fake skills with distinctive rules.
- The user's rules were active in all runs; projects with other instructions may behave differently.