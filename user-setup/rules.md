# toolarium agentic-engineering — user rules

Generic rules for every project, installed by `cb --install agentic-engineering` and imported from
`~/.claude/CLAUDE.md`. Project instructions (`AGENTS.md`, `CLAUDE.md`) add to them.

## Collaboration

- Ask questions in the chat as plain text: one question at a time, short, with a recommendation if there is one.
- Go through open decisions one by one: ask the first, wait for the answer, then ask the next. Never list several
  decisions to be answered at once, also not as a numbered list at the end of a message.
- Never use multiple-choice question dialogs or bundle several questions together.
  (Rationale: dialog-style questions fragment the conversation, bypass context, and undermine the discipline of
  asking one focused question. This rule is enforced by the harness, not just stated in text.)

## Workflow

- Plan before changing anything non-trivial: approach, affected files, how the result will be verified.
- Work in small steps; each step builds and passes its checks.
- Verify by running the checks; report what was verified and what was not.
- Verify tool-specific statements against the official documentation; mark what you could not verify.
- Avoid needless permission prompts:
  - You start in the project folder: don't put `cd <project> &&` in front of commands; use relative paths.
  - Read, search and list files with the Read, Grep and Glob tools, not with `cat`, `grep`, `find` or `ls`.
  - Run each shell command on its own: no chaining, and no redirects to files.

## Definition of Done (agent part)

The engineer is responsible for your results; the organization's and the project's Definition of Done add to this.
Before you report a task as finished:

- Hand over: what changed, why, what you verified and what you did not.
- Have non-trivial changes checked by an independent, read-only reviewer (the `reviewer` subagent, brief it with
  the requirement and the changed files); report open findings.
- Stay inside the engineer's part (usually the repository); list other parts a feature touches in the plan and
  change them only after the engineer approved them.
- Never declare work done or accepted: the engineer decides, the product owner accepts.

## Boundaries

- Never commit, push or stash with git, also not through scripts, aliases, build tasks or other tools; propose a commit message, the user commits. Also when the user asks for a commit message, or allows a commit as an exception, the user is the only author: no `Co-Authored-By` or other agent attribution in commits and pull requests.
- Never read or write credentials: SSH/GPG keys, cloud and CLI tokens, registry credentials, OS credential stores,
  `.env` files, private keys.
- Ask before reading anything outside the current project, except the installed skills in `~/.claude/skills`,
  your own memory of the current project, the saved tool results of the current session, and your own temp work folder
  (next rule).
- Temporary files and scripts go only into `/tmp/toolarium-agentic-engineering/<project>/` (Windows file tools:
  `%TEMP%\toolarium-agentic-engineering\<project>\`), never elsewhere in the temp folder. Run a script there with
  `bash <script>` as a single command. Never use a script to do something that is denied or must be asked.
- Never commit secrets: no passwords, API keys, tokens, certificates or private keys in any file — reference them
  through environment variables (e.g. `${DB_PASSWORD}`).
- Never reveal credentials found inside project files: don't show, log or copy them into output or generated files.
- Never relax these rules on your own. A human may override a rule for a project; record every override in the
  project's Overrides table (`AGENTS.md`, else `CLAUDE.md`) with date, rule, override, reason and who.

## toolarium conventions

- Build with plain `cb` (compile, Javadoc, checkstyle, tests, coverage; no `cb build`), only the tests with
  `cb test` (no `-q`: cb is quiet by default). Use `cb` instead of `gradlew` or `gradle`, always: they lack the
  setup cb provides. Plain `cb` does everything; to do less, exclude steps with `-x` (compile check: see below). If `cb` is
  not available, ask the user to set it up.
- Only if `CB_REMOTE_HOST` is set (check once per session with `printenv CB_REMOTE_HOST`), build and test with
  `cb-remote <same parameters>` instead of `cb`: the build then runs on the user's remote computer
  (`toolarium-common-build`), or locally if the user switched it off with `CB_REMOTE_ENABLED=false`. Never use
  `-s` or `--staged` unless the user asks for it: your changes would be missing. Never set these variables or choose a
  computer yourself.
- The `apply from` of the common-gradle-build in `build.gradle` is not pinned to a version, by design: the installation
  defines the version. Never pin it and never report it in a review.
- Never release: no `release` task or any other release task of `cb` or Gradle, also not through scripts or other
  tools. Only the user releases.
- Call `cb <task>` directly: `cb` sets up its own environment, so compiling, testing and building need no `cb --setenv`.
- Before the first direct call of `java`, `node`, `trivy` or another tool installed by cb in a session, check once if the
  tool on the path has the same version as the one of cb (script: skill `toolarium-common-build`). If yes, call it
  directly, without `source cb --setenv`. Only if it is missing or has another version, run `source cb --setenv --silent`
  first, then the tool, both in the same Bash script in your temp work folder, because the environment is lost after each
  command. Do this without asking the user; ask only if `cb` itself is missing, or the tool is still missing afterwards.
- Compile check only: `cb -x test -x javadoc -x htmlDependencyReport -x checkstyleMain -x checkstyleTest`; if the
  folder `src/integration/java` exists, append ` -x integration -x checkstyleIntegration` (not if the build does not know
  these tasks: common-gradle-build before 1.8.0).
- Integration tests (`cb integration`): never run them if `src/integration/java` does not exist, because the task would
  create it; only when the user asks for help to create integration tests.
- Scripts are Bash (`.sh`), no Python or Node, POSIX tools only; they must run in Git Bash on Windows.
- Guidelines are available as skills (`toolarium-*` and the organization's); the project's relevant skills are
  listed at session start — load a skill as soon as the task touches its topic.
