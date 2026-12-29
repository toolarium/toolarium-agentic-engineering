# Human roles and agent support

- **Status:** adopted
- **Applies to:** generic, claude-code
- **Last verified:** 2026-12-18 (Claude Code docs: permissions, sub-agents, hooks)

## Context

Agents produce a lot of work fast. Without clear human roles, nobody is really responsible for that work: changes
are approved without being read, agents drift into code other people look after, tests are weakened to pass, and
"done" is declared by whoever is closest — sometimes the agent itself.

## Practice

**Humans hold the roles; agents support them.** One person can hold several roles (in a small project often all of
them); an agent never holds a role.

| Role | Responsible for | Agents support with |
|---|---|---|
| Product owner | the result — what is built; accepts it through executable acceptance tests | drafts of acceptance criteria and tests (the product owner approves) |
| Software engineer | one part of the system (a service or several services): how it is built, and the agents' results in it | implementing; an independent read-only reviewer |
| Tester | an engineer whose part is the regression test suite | running the suite, finding gaps and flaky tests |
| Architect | the whole system and how the parts fit; the agent configuration (rules, skills, hooks, `agentic/`); owner of everything not assigned to a part | architecture checks, ADR drafts |
| Operations | deploy, monitoring, incidents | preparing manifests, pipelines, runbooks, analyses |
| Scrum Master (optional) | helping the team adopt the way of working with agents | — |

The engineers of a team are responsible together; each one looks after a part. **Security:** agents check
(guardrails, reviews, scans); the engineer is accountable for their part, the architect for the whole.

**Rules**

1. **Parts are coarse.** A part is a service or several services, usually one repository: inside it, the agent may
   change everything. Only for a repository with several services or teams, define the parts in `CODEOWNERS`
   (folder → engineer or team; the architect as fallback with `*` and for build, CI, `CODEOWNERS` and the agent
   configuration).
2. **Features across parts are planned.** The agent lists the parts a feature touches in its plan; the engineer
   approves each foreign part once, then the agent builds the whole feature. The owners review at the merge.
3. **Review where it adds value.** Always the agent reviewer; a human review by the owner for changes across parts
   (requested automatically by the git host through `CODEOWNERS` or the other repository's pull request);
   optionally another engineer in complex cases.
4. **Agents prepare, humans deploy.** No production access for agents by default (deny/ask rules); humans or the
   pipeline deploy. Exceptions are decided by operations and recorded as overrides.
5. **Only the product owner accepts.** The agent never declares work done or accepted.

**Definition of Done** — one for the team, with an agent part, never a separate standard for agents:

- **Team:** tests and acceptance tests pass; the engineer has read every change and can explain it; the owner
  reviewed changes across parts; no open security findings.
- **Agent:** hands over what changed, why, what was verified and what was not; an independent reviewer checked
  non-trivial changes; no foreign part without approval; never declares work done.

It is layered like the rest of the setup, and each layer only adds: the agent part comes with the generic rules,
the general and the organization config add `agentic/definition-of-done.md`, the project adds a *Definition of
Done* section to its `AGENTS.md`.

## Rationale

Implements [ADR 0001](../adr/0001-scope-and-principles.md) principles 1 (humans own intent and accountability — every
result has a responsible human), 2 (verification over trust — reviewer, tests, executable acceptance), 5 (least
privilege and reversibility — parts, asking at boundaries, no production access) and 6 (small, observable steps —
handover per step).

- **Evidence in this repository:** the [writer–reviewer experiment](../../experiments/2026-12-08-writer-reviewer-loop/README.md)
  showed that an independent, read-only reviewer finds real defects the writer's own tests missed (10 of 11
  findings valid) — the basis of the reviewer step.
- **Not yet validated:** the role model as a whole. Adopted as this repository's working standard (2026-12-18);
  an experiment in a real project (2–3 sprints) is planned to measure defects after merge, review effort, how often agents asked about foreign parts (and how
  often the answer was no), and how many reviewer findings were valid.

## Example

**One person, all roles (small project):** the same person builds, tests and accepts. The automated checks are the
second pair of eyes: the agent reviewer, the executable acceptance tests and the Definition of Done. There is no
review across parts, because there is only one owner.

**Fit with Scrum** (example, not a requirement; [Scrum Guide 2020](https://scrumguides.org/scrum-guide.html)):

| Scrum | This model |
|---|---|
| Product Owner | Product owner |
| Developers — accountable together for quality | engineers, tester, architect, operations; each looks after a part, optional peer review |
| Scrum Master | optional, for the way of working with agents |
| Definition of Done | the team's Definition of Done including the agent part |

**In Claude Code** (last verified 2026-12-18):

- Reviewer: a read-only subagent ([reviewer](../../user-setup/agents/reviewer.md)), installed by the toolarium setup
  into `~/.claude/agents/` for all projects; a project can override it in `.claude/agents/`. It runs on the
  session's model unless the setup is run with `--reviewer-model <model>`; whether a cheaper model reviews as well
  is not measured yet (part of the planned experiment).
- Part boundary = repository: Claude Code asks before writing outside the folder it was started in; open another
  repository of a planned feature once with `/add-dir` (or `--add-dir`). The hook `check-project-boundary` still asks
  once per session for reading and once for changes there.
- Definition of Done: the agent part is in the generic user rules; `agentic/definition-of-done.md` of the general
  and the organization config is added at session start by the `project-type-context` hook.
- Production: deny/ask rules for deploy commands in the organization's `agentic/permissions.txt`.
- Not built yet: a hook that reads `CODEOWNERS` and asks before edits in another owner's folder of the same
  repository.

## Anti-patterns

- **Rubber-stamping** — approving agent output without reading it; responsibility then exists only on paper.
- **Persona agents** — "product owner agent", "architect agent" handing work to each other: costly, detail is lost
  at every handoff, and nobody is responsible.
- **Separate standard for agents** — a weaker or stronger Definition of Done for agent work splits responsibility.
- **Fine-grained parts** — the agent asks constantly and people approve without reading.
- **Agent declares done** — "all tests pass, done" from the agent replaces neither the engineer's review nor the
  product owner's acceptance.

## Related

- Principles: [Humans own intent and accountability](../principles/humans-own-intent-and-accountability.md),
  [Verification over trust](../principles/verification-over-trust.md),
  [Least privilege and reversibility](../principles/least-privilege-and-reversibility.md),
  [Small, observable steps](../principles/small-observable-steps.md)
- Practices: [Plan → implement → verify](plan-implement-verify.md),
  [Delegate noisy work to subagents](delegate-noisy-work-to-subagents.md),
  [Enforce must-hold rules in the harness](enforce-rules-in-the-harness.md)
- Patterns: [Writer–reviewer loop](../patterns/writer-reviewer-loop.md),
  [Layered verification gates](../patterns/layered-verification-gates.md)
- Harness: [Subagents](../harness/subagents.md), [Permissions](../harness/permissions.md)
- Setup: [Organization layer](../organization-layer.md)
