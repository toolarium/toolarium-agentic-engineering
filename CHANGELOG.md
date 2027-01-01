# Changelog

All notable changes to this project are documented in this file.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/); versions follow
[Semantic Versioning](https://semver.org/).

## [0.6.13] - 2027-01-01
### Fixed
- Builds, compile checks and full test runs with `cb-remote` run without a prompt, like those with `cb`. Other tasks and
  options (e.g. `--host`, `--staged`) are still asked.
- Claude can no longer run release tasks with `cb-remote`: they are denied instead of asked, like those of `cb`.

## [0.6.12] - 2027-01-01
### Changed
- If `java`, `node`, `trivy` or another tool installed by cb is missing on the path or has another version than in cb,
  Claude sets the cb environment itself (`source cb --setenv`) before it calls the tool, instead of asking the user to do
  it and to restart. Project overrides for this are no longer needed.

## [0.6.11] - 2026-12-30
### Changed
- Claude builds and tests with `cb-remote` as soon as `CB_REMOTE_HOST` is set; `CB_REMOTE_ENABLED=true` is no longer
  needed. Set `CB_REMOTE_ENABLED=false` to build locally.
- Claude calls `cb-remote` without `--worktree`, because it builds all local files by default.

## [0.6.10] - 2026-12-30
### Added
- New skill `toolarium-fix` (draft): fixes findings of a deep review report, selected by number or severity, e.g.
  `/toolarium-fix 1,3,5-8`. After one approval it writes tests, fixes the code with parallel subagents, runs the full
  build (all tests pass, no warnings) and has every fix reviewed. It asks again only if something that works correctly today
  would change. The progress is kept in `docs/review/<report>-fix.md`.
- New subagent `fixer`, installed by the setup and used by `/toolarium-fix`: it can read and edit files, but has no shell.
  Its model is set with `--fixer-model` (default `inherit`) and kept for later runs.
- Claude asks before it accesses another project: once per session for reading, and once more for changes and shell
  commands. Paths in no Git repository are asked every time, except Claude's own memory of the project and saved tool
  results of the session. This can't be switched off with `hooks=off`.
- Chained shell commands, redirects to files (also with `tee`) and shell commands that read files (e.g. `cat`, `grep`, `ls`, `cut`, `sort`) are denied.
- New skill `toolarium-java-decompiler`: Claude can read the code of a Java library without source code, with the
  toolarium-java-decompiler from Maven Central (needs Java 21). The checksums of the downloaded files are checked.
- Claude builds and tests on a remote Linux computer with `cb-remote`, only if `CB_REMOTE_ENABLED=true` (default
  `false`) and `CB_REMOTE_HOST` are set. It needs a common-build version with `cb-remote`.

### Changed
- `/toolarium-deep-review` names the command that fixes its findings at the end.
- Claude runs the tests with `cb test` instead of `cb test -q`, because cb is quiet by default. `cb test -q` is now asked.
- Claude always builds with `cb`: running `gradlew` or `gradle` is now denied, also in scripts of the temp work folder. Without
  `cb`, it asks the user to set it up. Projects that are not built with `cb` can opt out with `hooks=off`, which also
  switches off the other hooks that can be opted out.
- Claude asks for `cb --setenv` only for direct calls of tools such as `java`, `node` or `trivy`, not for `cb` itself.
- Reviews no longer report that the common-gradle-build in `build.gradle` is not pinned to a version: this is by design.
- Changelog entries always go to the version in the `VERSION` file, never to `[Unreleased]`.
- The hook template `stop-require-tests.sh` only warns if neither `cb` nor `TEST_COMMAND` is available.

## [0.6.9] - 2026-12-28
### Added
- The Java coding standards define null handling: public methods reject an invalid `null` parameter with an
  `IllegalArgumentException` instead of a `NullPointerException` or a returned `null`, and `null` is only allowed if the
  Javadoc defines its meaning. Different handling is fine if it is clearly documented. The Java testing standards ask for tests of both cases.
- Support for integration tests in `src/integration` (common-gradle-build 1.8.0 or newer): Claude knows how to write them and
  runs `cb integration` after a change they cover, but never in projects without this folder.
- In projects with integration tests, the compile check and the build run without a permission prompt also with
  `-x integration`; `cb integration` itself is still asked.

### Changed
- `/toolarium-deep-review` reads the integration tests in `src/integration`, but never runs them unless the user asks for it.
- `/toolarium-deep-review` checks the null handling of public methods in Java projects. Existing projects can get
  additional findings, mostly low ones.

## [0.6.8] - 2026-12-27
### Added
- `/toolarium-deep-review` also reports the result of Javadoc and checkstyle, builds the container image if the project has
  one, and reports vulnerabilities if `CB_VULNERABILITY_SCANNER_ENABLED=true` is set and Trivy is installed.
- `cb`, `cb dockerBuild` and `cb` without Javadoc or checkstyle (`-x javadoc`, `-x checkstyleMain -x checkstyleTest`) run
  without a permission prompt.

### Changed
- Claude can no longer run the release tasks of `cb` and `./gradlew`: they are denied instead of asked.
- `/toolarium-deep-review` runs the normal build `cb` instead of single tasks, now also for Quarkus services. As in every
  build, an outdated Quarkus version is raised or migrated; the review then reports it and does not build again.
- `/toolarium-deep-review` also looks for documented promises without a test, and for tests that reach their case only by
  chance or are skipped silently.
- The report of `/toolarium-deep-review` describes a test for each critical and high finding that would prove the problem.
  After the review it offers to write and run these tests, and does so only after a yes.

### Fixed
- `/toolarium-deep-review` looked for existing test and coverage results in the wrong folders, and it could
  ask for permission to create the coverage report.

## [0.6.7] - 2026-12-27
### Changed
- `/toolarium-deep-review` lists all low findings in the report instead of at most 10 for each subagent. The chat still
  shows only their number if there are many findings.
- `/toolarium-deep-review` lists findings which its own check refuted, with the reason, instead of dropping them.

## [0.6.6] - 2026-12-25
### Changed
- `/toolarium-deep-review` checks performance, thread safety, resilience and memory also across all packages, with one
  additional subagent when these dimensions are selected. This uses more tokens.
- `/toolarium-deep-review` with selected dimensions reports only findings of these dimensions, and with `tests` alone it
  starts only the check of the tests.

### Fixed
- `/toolarium-deep-review` no longer asks for permission to read `~/.claude/agents`.
- On macOS, the organization's skills could be missing at session start when long descriptions contained umlauts or other
  special characters.

## [0.6.5] - 2026-12-25
### Added
- The compile check, tests and build run without a permission prompt in exactly the forms the user rules name (e.g.
  `cb test -q`, `cb build`, `./gradlew build`), also `cb jacocoTestReport` and `git rev-parse`. Other tasks are still
  asked.
- Claude and its subagents read the installed skills in `~/.claude/skills` without a permission prompt.
- `/toolarium-deep-review` also checks correctness, e.g. wrong results for edge input or behaviour that differs from the
  documentation.

### Changed
- `/toolarium-deep-review` splits the work by package instead of by dimension, so the classes are read completely,
  and reports fewer low findings (at most 10 for each subagent). Packages left out in large repositories are listed in
  the report.
- `/toolarium-deep-review` runs the tests in the repository instead of a temporary copy. For Quarkus services it runs no
  build, because the build can migrate the service, and uses existing test results instead.
- User rules: Claude reads and searches files with its own tools, runs shell commands one at a time and no longer puts a
  `cd` to the project in front of them. Claude Code asks for some of these combinations even when `cd` is allowed.

### Fixed
- `/toolarium-deep-review` asked for permission for many small steps: it now searches and reads with Claude's own tools
  instead of shell commands.

## [0.6.4] - 2026-12-24
### Added
- New hook `block-git-write`: Claude is denied `git commit`, `git push` and `git stash` also in forms the deny rules
  don't match, e.g. `git -C <dir> push` or `bash -c "git push"`. Commands that only mention such a git command are denied
  as well. It is a safety net, not a guarantee: a script or build task that runs git is not recognized. There is no
  project opt-out.
- Routine local commands run without a permission prompt: `cd`, `mkdir`, `git status`, `git diff`, `git log`,
  `git show` and `git ls-files` (asked with `--output` or `--no-index`, and for `git diff` with paths outside the
  project). The setup adds them as allow rules to the user settings; organizations can still only add deny and ask
  rules.
- Temp work folder: Claude creates, reads and changes files in `<temp>/toolarium-agentic-engineering/` without a
  prompt and keeps its temporary files there. The new hook `check-temp-script` checks shell scripts in this folder
  before they run: scripts with forbidden actions (git commit, push or stash, credentials, deny rules) are denied,
  and all others are asked as before. Without Git Bash (Windows), the hook is not active.

### Changed
- `git stash` is denied for Claude in all projects; before, it was asked.
- `/toolarium-deep-review` splits the work over subagents that run in parallel, usually one per dimension and in large
  repositories also by module, and has the critical, high and medium findings checked by an independent subagent. It
  is meant to be faster and more thorough in large repositories, but uses more tokens.
- `/toolarium-deep-review` writes its report to `docs/review/<yyyymmdd>-<run number>.md` in the reviewed repository and
  shows the findings in the chat as a table sorted by severity. Tests run on a temporary copy of the repository.
- User rules: Claude calls `cb` directly and no longer runs `source cb --setenv`, to avoid repeated permission
  prompts. If the cb environment is needed, it is set in the shell before Claude is started.

### Fixed
- The credential check also recognizes names in upper case, `.env` files with several suffixes, and a `.env` file named
  after `.env.example` or at the start of a line.

## [0.6.3] - 2026-12-22
### Added
- New skill `toolarium-deep-review` (draft): a read-only deep analysis of a whole repository — performance,
  security, resilience, thread safety, memory, and what the unit tests cover and where the gaps are — with a
  ranked report. It runs only when started with `/toolarium-deep-review`, optionally limited to some dimensions
  (e.g. `/toolarium-deep-review security,memory`). Covers all project types, in most detail Java libraries and
  Quarkus services.
- New eval `organization-skill-recall`: measures how reliably Claude reads and follows organization skills listed
  at session start, compared with skills installed the normal way.

## [0.6.2] - 2026-12-21
### Fixed
- Organization skills are no longer lost at session start when an organization or its general config has many
  skills: the session-start context is kept within Claude Code's limit for hook output (10,000 characters) by
  shortening or leaving out skill descriptions, so every skill name stays listed. If the organization's rules alone
  are too large for the limit, a warning tells the user. Session start is also faster with many skills. Recommended
  sizes for organization rules and skill descriptions are documented in the organization layer.
- Descriptions of organization skills are read in full: also when written over several lines without `>` or `|`,
  when they contain blank lines, and when the `SKILL.md` starts with a UTF-8 byte order mark.

## [0.6.1] - 2026-12-20
### Fixed
- The setup no longer prints `No such file or directory` errors for common-build config folders in
  `~/.common-build/conf` that have no `lastCheck.properties`; such folders are skipped.

## [0.6.0] - 2026-12-19
### Added
- Quarkus skills: `%test.quarkus.log.file.rotation.rotate-on-boot = false` for services with a log file in their tests
  (`toolarium-quarkus-application-properties`, `toolarium-quarkus-migration`).
- Quarkus migration: one skill `toolarium-quarkus-migration` replaces `toolarium-quarkus-migration-3.20-to-3.40` and
  `toolarium-quarkus-migration-3.40-to-4.0`; each step is loaded only when needed. It follows the migration of
  common-gradle-build v1.7.0: the build migrates a service when `defaultQuarkusPluginVersion` is raised and stops for the
  review, `cb migrate-quarkus-lts` migrates a single service, new projects start on 3.40.2.1. The setup removes the two
  old skills from `~/.claude/skills`.
- New skill `toolarium-changelog`: changelog entries from the product view (features, changed behaviour, configuration,
  no implementation details) in the format the toolarium-changelog-parser validates; part of every project type.
- The user is the only author of a commit: also when the user asks for a commit message or allows a commit as an
  exception, there is no `Co-Authored-By` or other agent attribution. The setup sets `attribution` (`commit`, `pr`) to
  empty in `~/.claude/settings.json`.
- Open decisions are asked one by one: the agent asks the first, waits for the answer, then asks the next (user rules
  and the vendor-neutral `AGENTS.md` template).

## [0.5.0] - 2026-12-18
### Added
- Principles (ADR 0001 and nine principle documents), harness definitions and first practices.
- Claude Code and vendor-neutral (`AGENTS.md`) templates, including hooks for credential protection, override
  recording, linting and tests.
- User setup installed by `cb --install agentic-engineering`: `bin/agentic-setup.sh` (Linux, macOS, Git Bash),
  `bin/agentic-setup.bat` (Windows; falls back to `agentic-setup.ps1` without Git Bash). Imports the generic rules
  into `~/.claude/CLAUDE.md` and merges permission rules, locked modes and hooks into `~/.claude/settings.json`,
  keeping the user's own settings.
- Test scripts (`test/bin/`) and GitHub workflows for tests and releases.
- Guideline skills (`skills/`) for build, Java coding standards and testing, documentation, Dockerfile, Liquibase
  and Quarkus (build, application properties, service access with internal vs. external services — circuit breaker
  only for external ones, Prometheus metrics, health checks, migrations 3.20 → 3.40 and 3.40 → 4.0), loaded only when
  a task needs them.
- Project types (`project-types/`): the `project-type-context` SessionStart hook adds the relevant skills of the
  project's `projectType` (gradle.properties) to the session, without changing project files.
- Organization layer: an `agentic/` folder in the cb organization config adds rules, deny/ask rules, skills,
  project-type lists and hooks. It is resolved per project at runtime (cb selects the organization config by the
  project's git remote URL; ADR 0002): the `project-type-context` hook adds the organization's `rules.md` and lists
  its skills, the `organization-hooks` dispatcher runs the hooks of its `hooks.json` (scripts referenced through
  `${AGENTIC_ORGANIZATION_DIR}`). Only the deny/ask rules are installed, combined from all organization configs
  found (`$CB_CUSTOM_RUNTIME_CONFIG_PATH`, the current version of every config in `~/.common-build/conf`,
  `--organization <dir>`).
- General config shared by several organizations (ADR 0003): an organization fetches it into `parent/` of its
  organization config with `bin/agentic-parent-update.sh`/`.bat`, called from its `cb-custom` script. Its rules,
  skills, project-type lists, hooks, deny/ask rules and data-privacy files are combined with the organization's;
  the organization wins on skill names and keys.
- Practice *Human roles and agent support*: humans hold the roles (product owner, software engineer,
  tester, architect, operations), agents support them; one Definition of Done with an agent part. The agent part is
  in the generic user rules; `agentic/definition-of-done.md` of the general and the organization config is added at
  session start; projects add theirs in `AGENTS.md`. Read-only reviewer subagent (`user-setup/agents/reviewer.md`),
  installed by the setup into `~/.claude/agents/` (managed like the skills; the user's own agents are kept); its
  model is set with `--reviewer-model` (default `inherit`) and kept for later runs.
- Hooks: fast path without starting processes when there is nothing to do (no word list, no organization
  `hooks.json`); the organization lookup is cached per project without processes. Measured on Windows: ~130–160 ms
  instead of ~300–500 ms per tool call.
- Data-privacy hooks: protected words from `custom-data-protection-words.txt` (organization `conf/` combined with
  the project's `conf/`) are replaced by deterministic tokens `p_<12 hex>` (keyed SHA-256, case-insensitive, also
  inside camelCase and `_` identifiers, original spelling kept) on `Read` and in the output of `Bash`, `Grep`, `Glob`,
  `WebFetch`, `WebSearch` and MCP tools, and restored in the input of `Edit`, `Write`, `Bash` and `Grep` and in
  written files. Word list, key and session lookup are denied for reading and editing. Reduces what reaches the
  model, not a guarantee (see README, Data privacy).
- Project opt-out: `.toolarium-agentic-engineering` with `hooks=off` switches the hooks off for a project, only
  together with a recorded Overrides entry; the agent may not change the file.
