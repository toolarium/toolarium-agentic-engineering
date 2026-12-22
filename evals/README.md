# Evals

Repeatable tests that measure whether an agent setup or practice produces the intended outcome.
Each eval lives in its own directory with: goal, setup (harness, model, version), task set, scoring method and
how to run it. Generated results go to a git-ignored `results/` folder, or outside the repository when the eval
starts Claude Code in them (it would load this repository's instructions); summarized findings are linked from the
practice they validate.

## Evals

- [organization-skill-recall](organization-skill-recall/) — how reliably Claude reads organization skills listed by
  the session-start hook, compared with installed skills
