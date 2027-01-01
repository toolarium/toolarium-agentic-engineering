# toolarium-agentic-engineering

Best practices, patterns and reusable building blocks for **agentic, automated software development**.

This repository collects and develops know-how on how to build software with AI agents: how to set up the
harness, structure the work, keep agents safe and effective, and measure whether it actually works.
The current focus is the Claude ecosystem (Claude Code, Claude Agent SDK, Claude API); the core content is
kept vendor-neutral, tool-specific material is clearly marked.

> Works with [**common-build**](https://github.com/toolarium/common-build) — installs and updates this setup with
> `cb --install agentic-engineering` and provides the organization config (`agentic/`, `conf/`) per project — and
> [**common-gradle-build**](https://github.com/toolarium/common-gradle-build) — its `projectType` selects the
> relevant guideline skills, and a new `organization-config` project gets samples of all organization files.
> Both are optional: without them, the setup scripts install the same, without organization and project types.

## Human in the loop

Agents do the work; **humans decide and are responsible** for the result. Every agent result belongs to a person,
and the human is in the loop at the points where it matters — not at every keystroke:

```
Goal -------------> Plan -------------> Implement --------> Review -----------> Accept -----------> Deploy
product owner       agent proposes,     agent, small        reviewer agent,     product owner       human or
                    engineer approves   checked steps       then engineer                           pipeline
                                                            (other part: owner)
```

| Step | Who decides | What the agent does |
|---|---|---|
| Goal and acceptance | product owner | drafts acceptance criteria and tests |
| Plan, including other parts a feature touches | software engineer | proposes approach, affected parts and checks |
| Implementation | — | works in small, checked steps; hands over what changed and what was verified |
| Review | engineer; the owner of another part for changes there | an independent, read-only reviewer checks first |
| Done and accepted | engineer and product owner — never the agent | — |
| Deploy | a human or the pipeline | prepares manifests and pipelines; no production access |

One person can hold several roles; an agent never holds one. The setup enforces what must always hold (no commits,
pushes or stashes by the agent, no credentials, no relaxed rules without a recorded override). See
[Human roles and agent support](docs/practices/human-roles-and-agent-support.md) and the principle
[Humans own intent and accountability](docs/principles/humans-own-intent-and-accountability.md).

## What this repository defines

> The human decides and is accountable. The agent works in small, checked steps.
> Rules that must always hold are enforced by the tool, not just written down.

The content is organized in three layers:

**Principles** — the *why* (vendor-neutral, stable)

| Principle | In short |
|---|---|
| Humans own intent and accountability | Set the goal, accept the result, own what ships |
| Verification over trust | Every result must be checkable — unverified work isn't done |
| Enforce deterministically | Use permissions, hooks and CI — not "NEVER" in caps |
| Context is a scarce resource | Keep instruction files short; delegate noisy work to subagents |
| Least privilege and reversibility | Only the access needed; prefer undoable actions; gate irreversible ones |
| Small, observable steps | Work in increments that can be inspected and rolled back |
| Evidence over opinion | Back claims with sources, experiments or evals |
| Vendor-neutral core | Generic rules first; tool-specific details in a separate layer |
| Dogfooding | This repository applies its own rules to itself |

**Practices** — the *what* (concrete, actionable)

- Keep the instruction file lean
- Enforce must-hold rules in the tool, not in text
- Plan → implement → verify (with human approval at the plan step)
- Give the agent fast, precise feedback
- Delegate noisy work to subagents
- Date and verify every tool-specific claim
- Keep shared instructions in AGENTS.md; import in CLAUDE.md
- Test templates in your own repo first
- Human roles and agent support — humans hold the roles, agents support them

**Patterns** — the *how* (reusable workflows)

- **Layered verification gates** — lint → tests → CI → human review, each reporting back to the agent
- **Research fan-out** — parallel read-only subagents per sub-question, merged in the main session (~2.6× faster)
- **Writer–reviewer loop** — a fresh reviewer agent checks the change and returns findings; writer fixes, human decides

The installation adds these as enforced rules to your global Claude Code setup — see [user-setup/rules.md](user-setup/rules.md).

## Installation

The installation sets up Claude Code for **all your projects** with the generic rules and protections of this
repository. It changes only your Claude Code user folder (`~/.claude`, or `$CLAUDE_CONFIG_DIR`).

There are two ways to install it; both run the same setup and give the same result:

| | common-build (recommended) | Setup scripts |
|---|---|---|
| Needs | [common-build](https://github.com/toolarium/common-build) (`cb`) | nothing besides this package |
| Install | `cb --install agentic-engineering` | download and extract a release, run the setup script |
| Update | `cb --install agentic-engineering` once a new default version is defined | extract the new release, run the setup script again |
| Location | your devtools folder | any folder you choose |

### Option 1: common-build (recommended)

```
cb --install agentic-engineering
```

`cb` downloads the release of its default version, extracts it into your devtools folder and runs the setup script
(`bin/agentic-setup.sh`, on Windows `bin\agentic-setup.bat`). To update, run the same command once a new default
version is available.

### Option 2: setup scripts

Without `cb`, download and extract a release archive from the
[releases](https://github.com/toolarium/toolarium-agentic-engineering/releases) (or clone the repository), then run:

| Platform | Command |
|---|---|
| Linux, macOS, Git Bash | `bin/agentic-setup.sh` |
| Windows command prompt | `bin\agentic-setup.bat` |

`bin\agentic-setup.bat` uses Git Bash when it is installed; without Git it falls back to PowerShell
(`agentic-setup.ps1`), which installs everything except the hooks (they need Bash).
Options: `--claude-dir <dir>` to set up another Claude folder; `--reviewer-model <model>` and
`--fixer-model <model>` to run the reviewer or the fixer subagent on another model (`inherit` = the session's model, the
default; or `sonnet`, `opus`, `haiku`, a model ID) — kept for later runs, also those cb starts after an update.

Keep the extracted folder: your setup references the rules and hooks in it. After moving it or installing a new
version, run the setup again.

### What the setup does

| File in `~/.claude` | Change |
|---|---|
| `CLAUDE.md` | Adds a marked block that imports [user-setup/rules.md](user-setup/rules.md) (collaboration, workflow, Definition of Done (agent part), boundaries, toolarium conventions) |
| `settings.json` | Adds the rules of [user-setup/permissions.txt](user-setup/permissions.txt) (deny `git commit`/`git push`/`git stash`, release tasks of `cb`, `cb-remote` and `./gradlew`, and reading or writing credentials; allow read-only git commands, `cd`, `mkdir`, the build (`cb`, `cb test`, `cb dockerBuild`, `cb-remote`, `cb-remote test`) and files in the temp work folder `<temp>/toolarium-agentic-engineering/`) plus the deny/ask rules of all organization configs found, disables the `auto` and `bypassPermissions` modes and the agent attribution in commits and pull requests (`attribution`), and registers the hooks [block-credential-access](templates/claude-code/hooks/block-credential-access.sh), [block-git-write](templates/claude-code/hooks/block-git-write.sh), [block-gradle](templates/claude-code/hooks/block-gradle.sh) (denies `gradlew` and `gradle`, `cb` is used instead), [check-temp-script](templates/claude-code/hooks/check-temp-script.sh) (checks scripts in the temp work folder), [check-project-boundary](templates/claude-code/hooks/check-project-boundary.sh) (see [Project boundary](#project-boundary)), [check-override-recorded](templates/claude-code/hooks/check-override-recorded.sh), [project-type-context](templates/claude-code/hooks/project-type-context.sh), [organization-hooks](templates/claude-code/hooks/organization-hooks.sh) and the data-privacy hooks ([pre](templates/claude-code/hooks/data-privacy-pre-tool-use.sh), [post](templates/claude-code/hooks/data-privacy-post-tool-use.sh)) |
| `skills/` | Installs the guideline skills of [skills/](skills/) — loaded only when a task needs them |
| `agents/` | Installs the subagents of [user-setup/agents/](user-setup/agents/): the read-only [reviewer](user-setup/agents/reviewer.md), and the [fixer](user-setup/agents/fixer.md) without a shell, used by the fix skill |
| `toolarium-agentic-engineering.managed`, `.skills`, `.agents` | The rules, skills and agents added by the setup, so an update can remove what is no longer provided |
| `toolarium-agentic-engineering.properties` | Installed version, folder and date |

### Guidelines and project types

Guidelines are [skills](skills/): only a one-line description per guideline is always loaded, the full text when a
task needs it. At the start of each session, the `project-type-context` hook reads `projectType` from the project's
`gradle.properties` (the common-gradle-build project types) and adds the names of the relevant skills, listed in
[project-types/](project-types/). No project file is changed.

`/toolarium-deep-review [dimensions]` (without dimensions: all) runs a deep analysis of the whole repository (correctness,
performance, security, resilience, thread safety, memory, test coverage and gaps). The review changes no code: it only writes its
report and runs the normal build, which can also update `.gitignore` and the Git index (see below). It runs only when started by the user and is not listed for any project type.
The work is split by package over parallel subagents; one more checks performance, thread safety, resilience and memory
across all packages, and one runs the build and checks the tests (at most 8 for the analysis, depending on the
dimensions). Separate subagents check the findings from medium severity upwards. The report is written to
`docs/review/<yyyymmdd>-<run number>.md` in the reviewed repository, and the chat shows the findings as a table sorted by
severity. Most of the subagents are the `reviewer` subagent, so a model set with `--reviewer-model` also applies to the
deep review.

The report describes a test for each critical and high finding. At the end, Claude asks whether it should write and run
these tests. Only after a yes it adds them to the project's test code and reports for each finding whether the problem was
reproduced. A test that reproduces a problem fails until the finding is fixed.

With common-gradle-build, the review runs the normal build `cb`, including the container image if the project has one. As
in every build, an outdated Quarkus version is raised or migrated; the review then reports it. Set these variables before
you start Claude if you want them: `CB_VULNERABILITY_SCANNER_ENABLED=true` (scan with Trivy, which must be installed) and
`CB_DISABLE_GIT_CLEANUP=true` (the build leaves the Git index and `.gitignore` unchanged).

The review reads the integration tests in `src/integration` but never runs them, also not with
`CB_INTEGRATION_ENABLED=true`, unless you ask for it when you start the review.

`/toolarium-fix [report] [findings]` (draft) fixes findings of such a report. Findings are given by their number in the
report or by severity; without a report, the newest one is used:

| Example | Fixes |
|---|---|
| `/toolarium-fix 1,3,5-8` | these findings of the newest report |
| `/toolarium-fix 20261224-1 critical,high` | all critical and high findings of this report |
| `/toolarium-fix` | shows the findings and asks which ones |

Claude shows a short plan and asks for approval once. Then subagents write a test for each finding where possible and fix
the code in parallel; the `fixer` subagent can only read and edit files. Bugs such as a `NullPointerException`, and everything the
guidelines already decide, are fixed without asking. Claude asks again only if something that works correctly today would change, e.g. a
renamed property or another REST path. Commit your own changes to the affected files first: Claude waits for that, so that they can't get
mixed up with the fixes. At the end, the full build must pass with all tests and without Javadoc, checkstyle or compiler warnings (also those that existed before), and the
`reviewer` subagent checks every fix. The progress is shown in the chat and kept in `docs/review/<report>-fix.md`, so an
interrupted run can continue. You review and commit the result. To avoid a prompt for each file edit, switch to the
`acceptEdits` mode before you approve; it also allows commands such as `rm` and `mv` inside the project without a prompt
(last verified 2026-12-29).

### Project boundary

The hook `check-project-boundary` enforces two rules of [user-setup/rules.md](user-setup/rules.md): ask before accessing
anything outside the current project, and run each shell command on its own.

| Situation | Result |
|---|---|
| Path in the current project (the Git repository the session was started in), `~/.claude/skills`, temp work folder | Not asked by this hook |
| Claude's own files, only with the file tools: the memory of the current project, and reading the saved tool results of the current session | Not asked by this hook |
| First read in another project (Git repository) | Asked once; a yes allows reading there for the rest of the session |
| First change or shell command in another project | Asked once more; a yes allows changes, shell commands and reading there for the rest of the session |
| Path in no Git repository, e.g. `~/.gradle` | Asked every time |
| Chained shell commands, redirects to files (also with `tee`, `Tee-Object` and `Out-File`), and reading files with `cat`, `grep`, `ls`, `cut`, `sort`, `wc` and similar (filtering output after a pipe is fine) | Denied |

If you start Claude in a folder with many projects, there is no current project: you are asked for each project. The
approvals are kept per session in `~/.claude/toolarium-project-access/`; the hook denies Claude access to this folder. Old files there can be
deleted. All other rules (credentials, Git, releases) also apply in approved projects.

This is a safety net, not a complete lock: paths that a script or program uses internally, symbolic links and MCP tools
are not checked. With Claude Code before 2.1.295, a crash or timeout of the hook lets the call through.

The hook only knows the default folder of Claude's memory. If you moved it with the Claude Code setting
`autoMemoryDirectory`, the new folder is treated like any other path: outside a Git repository, you are asked every time.

### Data privacy

Protected words (e.g. customer names) are replaced by tokens before Claude sees them, and restored before a tool
changes a file:

- **Files** (all optional; without any word list the hooks do nothing):

  | File | Organization (cb organization config) | Project (optional, adds words) |
  |---|---|---|
  | Word list | `conf/custom-data-protection-words.txt` | `<project>/conf/custom-data-protection-words.txt` |
  | Key | `conf/custom-data-protection-key.txt` | `<project>/conf/custom-data-protection-key.txt` (only used without an organization key) |

  The organization's `conf/` folder is `$CB_CUSTOM_RUNTIME_CONFIG_PATH/conf/` of the project's organization config
  (see [Organization layer](docs/organization-layer.md#one-organization-per-project)). Word lists have one word or
  phrase per line; `#` starts a comment, empty lines are ignored. The
  organization's and the project's word lists are combined. Both levels are protected the same way (see Privacy
  files below). A general config the organization inherits adds its `parent/conf/` files: its word list is combined
  as well, its key is used after the organization's key (see
  [Inheriting a general config](docs/organization-layer.md#inheriting-a-general-config-parent)).

  ```
  # conf/custom-data-protection-words.txt
  Acme Corp
  acme
  ```
- **Tokens:** `p_` plus 12 hex digits — the start of a SHA-256 over a secret key and the exact text. The same word
  always gets the same token (also across sessions), tokens are valid identifiers, and the original spelling is
  restored. Matching ignores case and needs a boundary on both sides — a non-letter (space, digit, `_`, punctuation)
  or a camelCase change — so `AcmeClient`, `acmeService`, `acme_lock` and `ACMEClient` are caught, `acmeville` is
  not. Overlapping words are replaced longest first.
- **Key:** any secret text on one line. The organization's key gives all members and projects the same tokens. Without
  any key file, a local key is generated once in `~/.claude/toolarium-data-privacy.key`.
- **Read:** Claude reads a masked copy in the temp folder — approved automatically inside the project, asked for
  outside. Credential files and binary files are never masked; the normal rules apply to them.
- **Edit, Write, Bash, Grep:** tokens in the tool input are replaced by the original text before the tool runs, so
  edits, commands and searches work on the real files. After `Write`/`Edit`, remaining tokens in the file are
  restored — also inside identifiers.
- **Tool output:** the output of `Bash`, `Grep`, `Glob`, `WebFetch`, `WebSearch` and MCP tools is masked before Claude
  sees it, so `grep p_… src/` searches the real words but returns tokens.
- **Privacy files:** word lists and keys of the organization and the project, the local key and the session lookup
  (`claude-privacy-*`) are denied for reading and editing in any folder, also through the shell. Maintain them
  yourself, not through Claude.
- **Audit:** with `CB_VERBOSE=true`, `$TMPDIR/claude-privacy-<session>.log` lists the masked files and tokens, never
  the words.

This reduces what reaches the model; it is **not a guarantee**. Not masked: words written together in lower case
(`acmeservice`), file and folder names in paths, your own messages and `@file` mentions, `CLAUDE.md`/`AGENTS.md`,
rules and memory, the git status in the system prompt, images and PDFs. Telemetry records tool output before it is
masked. Keep the word list in the organization config rather than in the project, and keep confidential data out of
projects where possible.

### Organizations

An organization adds its own rules, deny/ask rules, skills, project-type lists and hooks in an `agentic/` folder of its cb
organization config. cb selects the organization config per project (git remote URL), so the hooks resolve the
organization layer per project at runtime; only the deny/ask rules are installed, combined from all organization
configs found. Several organizations can share a general config: each organization fetches it into `parent/` with
[bin/agentic-parent-update.sh](bin/agentic-parent-update.sh) from its `cb-custom` script. See
[Organization layer](docs/organization-layer.md).

- **Your own settings stay:** keys, rules, hooks and text you added yourself are never changed or removed.
- **Backups:** every changed file is copied to `<file>.<timestamp>.bak` first.
- **Repeatable:** running the setup again changes nothing if nothing is new.
- **Safe on errors:** if `settings.json` is not valid JSON, nothing is changed.

To remove the setup, delete the marked block from `CLAUDE.md` and restore `settings.json` from a backup.

### Excluding a project

The setup applies to all projects. A project can opt out of parts of it:

| Part | Opt-out |
|---|---|
| Hooks (credential check, `gradlew`/`gradle` check, override check, project types and organization context, organization hooks, data privacy) | A file `.toolarium-agentic-engineering` in the project root with the line `hooks=off`, **and** a row for it in the Overrides table of the project's `AGENTS.md` or `CLAUDE.md` — without the row the hooks stay active. Only a human can create or change the file: the agent is denied editing it, also through the shell. |
| Rules text (imported via `~/.claude/CLAUDE.md`) | Not yet verified: Claude Code's `claudeMdExcludes` setting in the project's `.claude/settings.local.json`, listing the absolute path of your user `CLAUDE.md` (e.g. `"claudeMdExcludes": ["C:/Users/<you>/.claude/CLAUDE.md"]`). This also hides your own notes in that file. Check the result with `/memory`. |
| Deny rules, locked modes, the git commit/push/stash check (hook `block-git-write`) and the project boundary (hook `check-project-boundary`) | Not per project, by design: a deny in user settings can't be lifted by a project, and `hooks=off` does not apply to these hooks. The only way is starting Claude Code with `--setting-sources project,local`, which skips **all** user settings for that session. |

Example `.toolarium-agentic-engineering`:

```
hooks=off
```

and the matching Overrides row:

```markdown
| 2026-12-08 | toolarium-agentic-engineering hooks | off via .toolarium-agentic-engineering | <reason> | <name> |
```

## Contents

| Directory | What it contains |
|---|---|
| [docs/principles](docs/principles/) | Foundational, vendor-neutral principles |
| [docs/practices](docs/practices/) | Concrete best practices, one per file |
| [docs/harness](docs/harness/) | Harness concepts: loop, tools, permissions, hooks, memory, sandboxing |
| [docs/patterns](docs/patterns/) | Reusable workflow patterns |
| [docs/anti-patterns](docs/anti-patterns/) | Observed failure modes and how to avoid them |
| [docs/adr](docs/adr/) | Decision records for this repository |
| [docs/conventions](docs/conventions/) | Conventions for this repository's own artifacts (e.g. Bash scripts) |
| [templates/claude-code](templates/claude-code/) | Claude Code templates: CLAUDE.md, settings, hooks, skills, agents |
| [templates/generic](templates/generic/) | Vendor-neutral templates (AGENTS.md convention) |
| [bin](bin/) | Setup scripts (`agentic-setup.sh`, `.bat`, `.ps1`) |
| [user-setup](user-setup/) | Generic rules and permission rules installed into `~/.claude` |
| [skills](skills/) | Generic guideline skills (build, Java, testing, documentation, Dockerfile, Quarkus, Liquibase), the deep review and the fix skill |
| [project-types](project-types/) | Relevant skills per [common-gradle-build](https://github.com/toolarium/common-gradle-build) project type |
| [test](test/) | Test scripts for the setup and the hooks |
| [evals](evals/) | Evals that validate practices |
| [experiments](experiments/) | Time-boxed experiments with results |

Start with [ADR 0001 – Scope and principles](docs/adr/0001-scope-and-principles.md).

## Contributing

Contributions follow the rules in [AGENTS.md](AGENTS.md) — they apply to humans and agents alike.
In short: one topic per file, evidence over opinion, generic first and tool-specific second,
and every tool-specific claim carries a `Last verified` date.

## License

Licensed under the [Apache License, Version 2.0](LICENSE).
