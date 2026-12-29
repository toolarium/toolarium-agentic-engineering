---
name: toolarium-deep-review
description: Deep analysis of a whole repository (library or service) for correctness, performance, security, resilience, thread safety and memory, plus what unit tests cover and where the gaps are; changes no code (tests for serious findings only after a yes), runs parallel subagents and writes a report sorted by severity to docs/review. Started only by the user with /toolarium-deep-review [dimensions].
argument-hint: "[correctness,performance,security,resilience,thread-safety,memory,tests]"
disable-model-invocation: true
---

# Deep Review

Status: **draft** — the procedure and checklists are not yet validated by an experiment; the report says so in its
last section.

Analyse the whole repository in the current folder and report. **Change nothing** except the new report file in
`docs/review/`, which only you write: no other edits, no commits, no dependency updates, no fixes — suggested fixes go
into the report only. Subagents write nothing in the repository, apart from the build output of the tests. The only
exception are the tests of step 7, after the user agreed.

You are the **orchestrator**: map the repository, start the subagents, merge their results and write the report.
Leave the analysis itself to the subagents, so that your context stays small.

**Arguments**: `$ARGUMENTS`. They name the dimensions; none means all: correctness, performance, security, resilience,
thread-safety, memory, tests. Accept obvious variants (`perf`, `bugs`, `thread safety`, `concurrency`, `coverage`); if a
name matches no dimension, say so at the start of the summary, in the report and in the chat, and check the ones that
match (all, if none does).

**No needless prompts**: the user should not have to approve single steps. You and every subagent search and read with
the Read, Grep and Glob tools, not with shell commands (`cat`, `grep`, `find`, `ls`), stay inside the repository (except
for the skill files named below), and write no scripts or temporary files. Use the shell only for the version control and
build commands named here, each as a single command: no `cd`, pipe, redirect or chaining.

**Scope**: production code and its configuration. Leave out generated code (`build/`, `target/`,
`generated-sources`, `node_modules`) and earlier review or analysis reports (`docs/review/` and wherever else they are;
don't open them, and leave them out of searches). Treat test code, test fixtures and examples only under the tests
dimension — a password in a test fixture is no security finding unless it looks real.

## Procedure

### 1. Map the repository

Read the project's `AGENTS.md`/`CLAUDE.md` first. Then: project type (`projectType` in `gradle.properties`, else
from the build files), Java version (toolchain, `sourceCompatibility`, base image), framework versions, modules,
entry points (REST resources, messaging consumers, schedulers, `main`), configuration and profiles, persistence,
external calls, and the main dependencies with their versions. Note the packages with their number of source files, and
the number of test files. Search and list rather than reading whole source files, and write the result as a short map
(at most about 40 lines).

Record the state that is reviewed now, for the report: commit (`git rev-parse --short HEAD`) and `git status --short`.

### 2. Split the work

There are three kinds of analysis subagents, at most 8 in total. The selected dimensions decide which are needed:

| Selected | Package subagents | Runtime subagent | Tests subagent |
|---|---|---|---|
| all | yes | yes | yes |
| correctness or security | yes | if one of its dimensions is selected too | if tests is selected too |
| only performance, thread-safety, resilience or memory | yes | only if there are several package subagents | if tests is selected too |
| only tests | no | no | yes |

- **Package subagents**: each gets a group of related packages (or modules) and checks them for all selected dimensions
  except tests. So every class of these packages is read completely by one subagent that knows its context.
  - About 25 production source files per subagent, fewer if the files are large; a small repository needs only one.
  - Configuration, build files, Dockerfiles and scripts go to the subagent whose packages they belong to, else to the
    one with the fewest files.
  - Every production source file is assigned to exactly one package subagent or listed under "Not checked" (not if only
    tests is selected). If the
    limit does not cover a large repository, take the most critical packages first.
- **Runtime subagent**: at most one. It checks only performance, thread-safety, resilience and memory (as selected), but across all packages: how the code behaves under load, with several threads, on errors and
  over a long time. Package subagents easily overlook that while they check each method for wrong results.
- **Tests subagent**: exactly one, if tests is selected; the only one that runs the build.

### 3. Analyse in parallel

Start all analysis subagents **in one message**, so they run at the same time:

- **tests**: a `general-purpose` subagent, because it needs a shell.
- **all others**: the read-only `reviewer` subagent; if it is not installed, `general-purpose`.

Then wait for all of them; don't analyse the same code yourself in the meantime. If one fails or returns nothing
usable, start it once more; if it fails again, list its part under "Not checked".

A subagent knows only its brief. Give each one:

- the repository path, the map from step 1, its kind, its packages (runtime and tests subagent: all) and its dimensions;
- that it reviews **existing code of the whole scope, not a change**, and that the severities and return format of
  the brief replace its default ones;
- the scope rule and the rule against needless prompts above, and that it changes nothing and starts no further
  subagents;
- the absolute path of `checklists.md` in the base directory of this skill, and which parts to read: for each
  of its dimensions the generic part, plus Java for every Java project, Quarkus for a Quarkus service, and "Other
  types" where the repository has a frontend, scripts, a Dockerfile or Kubernetes files; the section "Java libraries"
  for a library. They are starting points, not limits: report any other real problem
  of the same dimensions;
- the absolute paths of the guideline skills that apply to its packages and dimensions (see below);
- the [analysis rules](#analysis-rules), the [severities](#severity) and the [return format](#return-format), copied
  into the brief;
- for the runtime subagent: the [runtime rules](#runtime-rules), copied as well, and that they replace the rule to read
  every production file;
- for the tests subagent: the [test rules](#test-rules) with the [build results](#build-results), copied as well, whether
  security is selected, whether the user asked to run the integration tests (only if they did so explicitly), and that the rule to read every production file does not apply: it reads the tests completely and
  production code only where it needs it to judge them.

If security is selected without tests, no build runs: list the vulnerability scan under "Not checked" in the report.

**Guideline skills** are the standard where they apply; they are in the sibling folders of this skill
(`../<name>/SKILL.md`): `toolarium-java-coding-standards`, `toolarium-java-testing`,
`toolarium-quarkus-external-service-access`, `toolarium-quarkus-application-properties`,
`toolarium-quarkus-health-checks`, `toolarium-quarkus-prometheus`, `toolarium-quarkus-build`, `toolarium-liquibase`,
`toolarium-dockerfile`. If the session context or the project's instruction files name organization guideline
skills, pass those too.

### 4. Merge

Combine the findings. Merge entries with the same cause, also across dimensions (an unclosed connection can come
from both memory and resilience): keep the highest severity and name all dimensions.

### 5. Verify independently

Give all critical, high and medium findings to a **new** `reviewer` subagent (else `general-purpose`) that did not
take part in the analysis; with more than about 15 findings, split them over two or three in parallel. Test gaps are
not verified. The brief has:

- the repository path, the map, and for each finding its number, location, claim, trigger, impact and severity;
- the task: try to **disprove** each finding. Does `file:line` exist and show the problem, does something elsewhere
  already handle it (a global timeout, a framework default, a wrapper, a newer runtime), and is the severity right?
  For a finding with a trigger, follow this input through the code step by step and compare the result with the claim;
- that these are findings about **existing code, not a change** with a requirement;
- the scope rule, and for a deviation from a guideline skill the absolute path of that skill;
- the [severities](#severity), copied into the brief; they replace the subagent's default ones;
- for a finding observed by running the build (failed test, Javadoc, checkstyle, image, vulnerability scan): the relevant
  output, and that it counts as proof; for a vulnerability, only check if the code or image really uses the package;
- the return format, which replaces the subagent's default one: **one line for every finding**, also the confirmed
  ones, with its number, `confirmed`, `refuted` or `suspected` (depends on runtime behaviour that can't be checked by
  reading), the reason, and a corrected severity if needed;
- the rule against needless prompts above, and that it changes nothing, starts no further subagents and never shows the
  value of a secret.

Move refuted findings to their own list in the report, with the reason; mark suspected ones, apply corrected severities,
sort again by severity (the low ones last and by package, those without a package at the end) and renumber all findings
from 1 without gaps. If a verdict looks wrong, check the code yourself. Mark every finding
without a verdict as not independently verified; if verification failed completely, say so in the summary.

### 6. Report

1. **Write the [report](#report)** to `docs/review/<yyyymmdd>-<run number>.md` in the reviewed repository, with today's
   date. The run number is the highest one of that day plus 1, starting at 1 (`20261224-1.md`, then `20261224-2.md`);
   never overwrite an existing report. Create the folder if it is missing.
2. **Answer in the chat** with the summary, one table of all findings sorted by severity (critical, high, medium,
   low), the test result if tests were selected, and the path of the report file:

   | # | Severity | Dimension | Finding | Location | Status |
   |---|---|---|---|---|---|

   `#` is the number of the finding in the report; status is `confirmed`, `suspected` or `not
   verified`. If there are more than about 30 findings, show the low ones only as a count.
3. If the file can't be written, say so and give the full report in the chat instead.
4. If the build raised the Quarkus version or migrated the service, say so first in the chat and at the start of the summary:
   the analysis may have read files from before or after the change.
5. If there are security findings, remind the user to check them before committing the report, above all in a public
   repository.
6. Compare `git status --short` with the state from step 1. If anything besides the report changed, tell the user what,
   and don't revert it: the user may have been working in the meantime.
7. If there are findings and the report file was written, name the command that fixes them, with the report and example
   numbers: `/toolarium-fix 20261224-1 1,3`. Don't start fixing yourself.

### 7. Offer the tests

Only if there are critical or high findings, confirmed or suspected, with a **Proof** in the report: after everything in
step 6, end the chat answer with one question, e.g. "Shall I write the tests for findings 1, 2 and 3?". Name those that
need Docker or a database. Then stop. Without a clear yes, write nothing. After a yes, for the findings the user agreed to:

1. If the build of this review stopped because it raised the Quarkus version or migrated the service, or if no build ran
   and the service is a Quarkus service, say before writing that running the tests can change the version and sources, and
   ask whether to run them or only write them.
2. Write the test into the test folders of the project, in the style of its existing tests (read them for this, also if
   the tests dimension was not selected) and by `toolarium-java-testing` in a Java project. Tests that need a real
   database or container go to the integration tests, if the project has them. Change only test code: no production
   code, no build files, and don't fix the finding.
3. Every test must end by itself: a time limit for deadlocks and endless waits, a small fixed size for memory and load.
   Don't write a test that could delete or overwrite files outside a temporary test folder, exhaust the memory of the
   computer, or reach a real external system; say so and leave it at the description.
4. Run only the new tests, by the [test rules](#test-rules), with a single command: `cb test --tests "<class>"`, in a
   project that isn't built with cb the command of its build tool (never `gradlew` or `gradle`); for integration tests the task or option
   the project defines for them. The user may have to approve it. If there is no such command, report "not run". Run new
   integration tests, also those of a project's own solution, only if the user also asked to run them (in
   `src/integration`: `cb integration --tests "<class>"`); say this in the question at the end of the chat answer.
5. Tell the user for each finding: the test **fails for the reason in the finding** (reproduced), passes (not reproduced:
   the finding is wrong or the test does not reach it; say which is more likely and why), or was not run. A compile error
   or another failure proves nothing: correct the test first. For a race, say how often it was run.
6. Add the result to the finding in the report file, if there is one: `Test: <class and method>, reproduced | not
   reproduced | not run`. If it was not reproduced, change the status in the entry and the table to `suspected`.
7. Compare `git status --short` again and name everything that changed besides the new tests and the report. Remind the
   user that failing tests break the build until the finding is fixed, so test and fix belong into the same commit.

## Analysis rules

- Read **every production source file of your packages completely**, and code of other packages where a call leads there.
  If you can't finish, cover the most critical files first and name every file you did not read.
- Only for the correctness dimension: for every public method, compare what the name, Javadoc and README promise with
  what the code does, for normal and for edge input.
- For every finding with a wrong result, name the **trigger**: a concrete input or call and the result.
- Check version-dependent points against the versions in the map.
- Never report that the `apply from` of the common-gradle-build in `build.gradle` is not pinned to a version (`master`, remote
  script, no checksum), in no dimension: this is by design, the installation defines the version.
- Report deviations from the guideline skills; don't repeat their rules.
- Check every finding against the code before returning it: the `file:line` exists and shows the problem, and
  nothing elsewhere already handles it. Drop what you can't show. Mark a finding `suspected` if it depends on
  runtime behaviour you could not check.
- Return **every** finding you can show in the code, also the low ones, without a limit on their number: never drop one
  silently because it is small. Pure style points and optimizations without a noticeable effect are no findings.
- Never show the value of a secret, only its location.

## Runtime rules

- First find the relevant classes in all packages with Grep: shared or static mutable state, locks and atomics, threads
  and executors, waits and sleeps, caches and growing collections, file, network and database access, resources that
  must be closed, serialization, catch blocks, and repeated work (calls, copies, regular expressions) in loops. Then
  read these classes completely.
- Read the configuration too (timeouts, pool sizes, cache limits, profiles, container memory): a limit that is set there
  is not missing, and values of different packages must fit together.
- Search and ask only for your dimensions. For each class, ask: what happens with many threads at once, with two calls on the same data, when settings change
  while calls are running, on an error halfway through, when another system is slow or down, with very large input, and
  after weeks without a restart?
- Report a performance problem only with its cost: what is repeated, blocked or copied, and when it becomes noticeable.
- Don't search for wrong results that have nothing to do with this, the package subagents do that; if you come across one,
  return it in one line.
- Under `not checked:`, name the classes you found but did not read.

## Test rules

- Before running, look at what the tests reach: test profiles (`%test`, `src/test/resources`) pointing to real
  hosts other than `localhost`, credentials from the environment, tests tagged as integration tests. Don't run
  tests that would reach real external systems; report them as not checked. Containers started by the tests
  themselves (Dev Services, Testcontainers) are fine.
- **Never release**: no `release` task or any other release task, in no form.
- **Never run integration tests**, also not indirectly: the user may have set `CB_INTEGRATION_ENABLED=true`. If the folder
  `src/integration/java` exists, append ` -x integration` to every build command below (`cb`, `cb dockerBuild`),
  also to the forms called exact; if checkstyle is left out too, append
  ` -x integration -x checkstyleIntegration`. Without the folder, or if the build does not know the task, append nothing.
  The build still compiles them and runs checkstyle on them. Only if the brief says that the user asked to run them, and
  the folder exists: build as above, then run `cb integration` once.
- **Read the integration tests** in `src/integration` like the other tests: they count when you judge what is covered, and
  coverage numbers without them are too low, so say so. Report them as "not run", with existing results and their date if
  there are any. Tests with containers in `src/test` are fine, the project decides that.
- Build in the repository itself, never in a copy. With cb, run plain **`cb`**: the normal build of
  the developers, with compilation, Javadoc, checkstyle of source and tests, tests and coverage report. No `cb build`, no
  separate `cb test` or `cb jacocoTestReport` before or after it (integration tests: see above). Only if its tests would reach real external systems,
  leave the build out and say so. Give the command the longest timeout (10 minutes).
- If Javadoc or checkstyle fails and stops the build, report that as a finding and run `cb` once more without the failed
  step, in exactly one of these forms: `cb -x javadoc`, `cb -x checkstyleMain -x checkstyleTest` or
  `cb -x javadoc -x checkstyleMain -x checkstyleTest`; with `src/integration/java`: `cb -x javadoc -x integration`,
  `cb -x checkstyleMain -x checkstyleTest -x integration -x checkstyleIntegration` or
  `cb -x javadoc -x checkstyleMain -x checkstyleTest -x integration -x checkstyleIntegration`.
- **Quarkus services** are built the same way. The build raises an outdated Quarkus version or migrates the service
  (`gradle.properties`, sources, `quarkus-migration.md`) and then stops for a restart. In this case don't start it again and
  revert nothing: return the changed files and say that the user should review them first; tests, image and scan are
  then not checked, unless there are existing [build results](#build-results); state their date.
- Without cb: never use `gradlew` or `gradle`; in a Gradle project report the build and tests as not checked and say that cb
  is missing. Other build tools: the project's test command. Image and vulnerability scan are not checked then.
- Record failing, skipped and disabled tests. If no coverage was measured, map each main class to its tests by name and by
  what the tests call, and say so.
- **Container image**, if the project has the task `dockerBuild` (project types `container`, `quarkus`, `java-application`, `nodejs`,
  `kubernetes-product`) and a Dockerfile or an image configuration: if `cb` did not build it, run `cb dockerBuild`, with
  the same `-x` options after it as the last successful `cb`. Report a failed build of the image itself as a finding; if
  Docker is not available, report the image as not checked.
- **Vulnerability scan**: `cb` scans the dependencies, and the image if one was built, if the user has set
  `CB_VULNERABILITY_SCANNER_ENABLED=true`; don't set variables yourself. Take the vulnerabilities from the output of the
  build and return them as **security** findings: package, version, CVE, fixed version
  and whether the image or a dependency is affected. If the scan did not run (variable not set, or Trivy not available),
  report it as not checked, with the reason. No scan output is not the same as no vulnerabilities.
  If security is not selected, give only the number of vulnerabilities per severity in the `build:` part.
- A build with common-gradle-build can remove files such as `.checkstyle` from the Git index and extend `.gitignore`. Name
  such changes in your result and don't revert them; `CB_DISABLE_GIT_CLEANUP=true` in the user's environment prevents them.
- If the build can't run, say so and continue with reading only.
- Add a `build:` part to the return format: the command, and for each of compilation, Javadoc, checkstyle, image and
  vulnerability scan: passed, failed or not checked (with the reason).
- Add a `tests:` part to the return format: the test result (passed, failed, skipped), coverage numbers if measured,
  what is well covered, and the gaps ranked by risk, each with the test to add. Gaps go only there; findings are
  real defects in the tests or the code, e.g. a failing test or one that calls a real external system.

### Build results

Folders of common-gradle-build; other builds use their own (e.g. `build/test-results/`, `build/reports/jacoco/`):

| Result | Folder |
|---|---|
| Unit tests | `build/reports/junit/` |
| Integration tests | `build/reports/junit-integration/`, only if they were run |
| Coverage | `build/reports/testcoverage/` (`jacocoTestReport.xml`), with the integration tests if they were run |
| Checkstyle | `build/reports/checkstyle/` (`main.html`, `test.html`, `integration.html`) |
| Vulnerabilities | none, only in the output of the build |

## Severity

- **critical** — exploitable, data loss or corruption, or an outage under normal load.
- **high** — likely failure or leak under realistic load or errors; a security weakness with a precondition; data loss
  or a silently wrong result for plausible input.
- **medium** — a real problem or wrong result in edge cases, or a missing safeguard where a default would usually save it.
- **low** — hardening, or a deviation from the guideline skills with little impact.

## Return format

Subagents return only this, without introduction or closing text:

- all critical, high and medium findings, ranked and kept short: `[severity] dimension — title`, `file:line` (all
  locations of the same problem), evidence (a short quote or description), trigger (if there is one: input and
  result), impact (what happens, when), suggested fix; for critical and high ones also the proof, only described, not
  written or run: a test that fails as long as the problem exists (setup, steps, expected result, and the database or
  other system it needs), or "no test possible" with the reason (e.g. a vulnerable dependency, a secret); add `suspected`
  where it applies;
- all low findings, one line each: `[low] dimension — title — file:line` (all locations of the same problem), with the
  trigger in a few words if there is one, and `suspected` where it applies;
- `not checked:` what was left out, with the names of files not read, and why.

## Report

The report file is Markdown and starts with `# Deep review <yyyy-mm-dd>, run <run number>`, followed by the repository
name, the commit and whether there were uncommitted changes (both from step 1), the dimensions, and your model (the
subagents may use another one; don't look up their definition). Then, in this order:

1. **Summary** — three to five sentences: overall state, the most important risks, and what to do first.
2. **Findings** — first the same table as in the chat, with the critical, high and medium findings and one last row with
   the number of low ones. Then the critical, high and medium ones
   in detail, sorted by severity. One entry per finding: `### <number>. [severity] dimension — title`, then
   `file:line`, the status, the evidence (a short quote or description of the code), the trigger if there is one, the
   impact (what happens, when), and the suggested fix. For findings that are critical or high after the verification add
   **Proof**: the test that would show the problem, described and not run, or in one line why no test can show it. Write it
   yourself if the verification raised the finding, and leave it out if it lowered it. Group repeated instances of
   the same problem into one entry with all locations.
3. **Low findings** — all of them, grouped by package (last group: build, configuration and several packages), one line
   each: `<number>. dimension — title — file:line` with all locations, the trigger if there is one, and the status. They
   are `not verified`, except those the verification lowered to low: add their suggested fix.
4. **Build and test coverage** (if tests is selected) — the result of each build step, also of the image and the
   vulnerability scan; test result (passed, failed, skipped), coverage numbers if measured, what is
   well covered, and the gaps: untested critical code first (error paths, concurrency, resilience, security checks,
   persistence), each with the test to add. Rank by risk, not by coverage percentage, and say that the gaps are not
   independently verified.
5. **Refuted** — findings the verification refuted, one line each: original severity, dimension, title, `file:line` and
   the reason, so that the user can disagree; leave the section out if there are none.
6. **Not checked** — dimensions, packages, files, tests or questions left out, and why (time, build failed, needs runtime
   data, external systems, subagent failed); how many subagents ran and how many findings the verification refuted;
   and that this review comes from a draft skill.
