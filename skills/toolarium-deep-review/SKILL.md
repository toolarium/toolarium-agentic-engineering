---
name: toolarium-deep-review
description: Deep analysis of a whole repository (library or service) for performance, security, resilience, thread safety and memory, plus what unit tests cover and where the gaps are; read-only, ends with a ranked report. Started only by the user with /toolarium-deep-review [dimensions].
argument-hint: "[performance,security,resilience,thread-safety,memory,tests]"
disable-model-invocation: true
context: fork
---

# Deep Review

Status: **draft** — the procedure and checklists are not yet validated by an experiment; the report says so in its
last section.

Analyse the whole repository in the current folder and report. **Change nothing**: no edits, no commits, no
dependency updates, no fixes — suggested fixes go into the report only. This skill runs in a general subagent
because it needs a shell for the build; the read-only `reviewer` subagent has none, so read-only is your duty here.

**Dimensions**: `$ARGUMENTS`. Empty means all: performance, security, resilience, thread-safety, memory, tests.
Accept obvious variants (`perf`, `thread safety`, `concurrency`, `coverage`); if a name matches no dimension, say so
at the start of the report and check the ones that match (all, if none does).

The checklists are in [checklists.md](checklists.md): for each selected dimension, the generic part plus the parts
for the project — Java for every Java project, Quarkus in addition for a Quarkus service, "Other types" otherwise —
and the section "Java libraries" for a library. They are starting points, not limits: report any other real problem
of the same dimension.

**Scope**: production code and its configuration. Leave out generated code (`build/`, `target/`,
`generated-sources`, `node_modules`), and treat test code, test fixtures and examples only under the tests
dimension — a password in a test fixture is no security finding unless it looks real.

## Procedure

1. **Map the repository.** Read the project's `AGENTS.md`/`CLAUDE.md` first. Then: project type (`projectType` in
   `gradle.properties`, else from the build files), Java version (toolchain, `sourceCompatibility`, base image),
   framework versions, modules, entry points (REST resources, messaging consumers, schedulers, `main`),
   configuration and profiles, persistence, external calls, and the main dependencies with their versions. Note the
   size: number of source and test files.
2. **Build and test** — only when the tests dimension is selected; otherwise skip to step 3.
   - Before running, look at what the tests reach: test profiles (`%test`, `src/test/resources`) pointing to real
     hosts other than `localhost`, credentials from the environment, tests tagged as integration tests. Don't run
     tests that would reach real external systems; report them under "Not checked". Containers started by the
     tests themselves (Dev Services, Testcontainers) are fine.
   - Run with cb: `cb test -q` (fallback `./gradlew test`; other build tools: the project's test command). Record
     failing, skipped and disabled tests.
   - Coverage: if the build has a JaCoCo report task (`jacocoTestReport` in the build or in `cb tasks`), run it
     (`cb jacocoTestReport`) and read `build/reports/jacoco/`. Otherwise map each main class to its tests by name
     and by what the tests call, and say that no coverage was measured.
   - If the build can't run, say so and continue with reading only.
3. **Analyse each selected dimension** with its checklist. Read the code where the risk is — entry points, shared
   state, I/O, external calls, configuration — rather than every file. In a large repository, cover the most
   critical modules first and say what was left out. Check version-dependent points against the versions found in
   step 1.
4. **Use the guideline skills as the standard** where they apply, by reading their `SKILL.md` in the sibling folder
   of this skill (`../<name>/SKILL.md`): `toolarium-java-coding-standards`, `toolarium-java-testing`,
   `toolarium-quarkus-external-service-access`, `toolarium-quarkus-application-properties`,
   `toolarium-quarkus-health-checks`, `toolarium-quarkus-prometheus`, `toolarium-quarkus-build`,
   `toolarium-liquibase`, `toolarium-dockerfile`. If the session context or the project's instruction files name
   organization guideline skills, read and apply those too. Report deviations; don't repeat their rules.
5. **Verify every finding** against the code before reporting it: the `file:line` exists and shows the problem, and
   nothing elsewhere already handles it (a global timeout, a framework default, a wrapper, a newer runtime). Drop
   what you can't show. Mark a finding `suspected` if it depends on runtime behaviour you could not check.

## Severity

- **critical** — exploitable, data loss or corruption, or an outage under normal load.
- **high** — likely failure or leak under realistic load or errors; a security weakness with a precondition.
- **medium** — a real problem in edge cases, or a missing safeguard where a default would usually save it.
- **low** — hardening, or a deviation from the guideline skills with little impact.

## Report

Reply with this report only (Markdown), in this order:

1. **Summary** — three to five sentences: overall state, the most important risks, and what to do first.
2. **Findings** — critical, high and medium, ranked by severity, at most 25 entries. One entry per finding:
   `[severity] dimension — title`, then `file:line`, the evidence (a short quote or description of the code), the
   impact (what happens, when), and the suggested fix. Group repeated instances of the same problem into one entry
   with all locations. If there are more than 25, list the rest in one line each.
3. **Low findings** — one line each: `dimension — title — file:line`.
4. **Test coverage** (if selected) — test result (passed, failed, skipped), coverage numbers if measured, what is
   well covered, and the gaps: untested critical code first (error paths, concurrency, resilience, security checks,
   persistence), each with the test to add. Rank by risk, not by coverage percentage.
5. **Not checked** — dimensions, modules, tests or questions left out, and why (time, build failed, needs runtime
   data, external systems); and that this review comes from a draft skill.
