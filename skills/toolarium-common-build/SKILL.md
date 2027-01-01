---
name: toolarium-common-build
description: Build, compile and test a project with the toolarium common-build (cb) — full build, compile check only, all unit tests, a single test class or method, integration tests — and run java, node, trivy or other tools installed by cb. Use whenever a project has to be built, compiled or tested, or such a tool is called directly.
---

# Common Build

Projects use the [toolarium common-build](https://github.com/toolarium/common-build) (`cb`), a wrapper around
Gradle, Maven and Ant. Always use `cb`, never `gradlew` or `gradle` directly: they lack the setup `cb` provides.
If `cb` is not available, ask the user to set it up.

`cb` sets up its own environment: no `cb --setenv` before it. Only a direct call of another tool can need it, see
[Java and other tools](#java-and-other-tools).

Plain `cb` does everything; to do less, exclude steps with `-x`:

| Instead of | Use |
|---|---|
| `./gradlew build`, `./gradlew clean build` | `cb` |
| `./gradlew compileJava`, `./gradlew classes`, `./gradlew testClasses` | `cb -x test -x javadoc -x htmlDependencyReport -x checkstyleMain -x checkstyleTest` (with `src/integration/java`: see [Integration tests](#integration-tests)) |
| `./gradlew test` | `cb test` |
| `./gradlew <task>` | `cb <task>` |

## Commands

| Purpose | Command |
|---|---|
| Full build: compilation, Javadoc, checkstyle, all tests, coverage report | `cb` |
| Full build without a step, e.g. because it fails | `cb -x javadoc`, `cb -x checkstyleMain -x checkstyleTest` |
| Compile check only (fast: skips tests, javadoc, reports, checkstyle) | `cb -x test -x javadoc -x htmlDependencyReport -x checkstyleMain -x checkstyleTest` |
| All unit tests | `cb test` |
| One test class | `cb test --tests "UnitTest"` |
| One test method | `cb test --tests "UnitTest.testMethod"` |
| Only the integration tests, if `src/integration/java` exists | `cb integration`, one class with `--tests "ExternalTest"` |
| Build the container image locally | `cb dockerBuild`, or `CB_BUILD_ALWAYS_DOCKER_IMAGE=true` so that `cb` builds it |
| Vulnerability scan (Trivy) of dependencies and image | `CB_VULNERABILITY_SCANNER_ENABLED=true`, then `cb` |

Set the variables in the environment before the agent starts.

Results: unit tests in `build/reports/junit/`, integration tests in `build/reports/junit-integration/`, coverage in
`build/reports/testcoverage/` (written after every test run), checkstyle in `build/reports/checkstyle/`.

## Java and other tools

A direct call of `java`, `node`, `trivy` or another tool installed by cb needs the cb environment only if the tool is not on
the path, or has another version than the one of cb. Scripts for this go into the temp work folder
`/tmp/toolarium-agentic-engineering/<project>/` and are run with `bash <script>`.

1. Check it once per session and tool, before the first call (`trivy` and `node`: `--version`):

   ```bash
   #!/usr/bin/env bash
   echo "path: $(java -version 2>&1 | grep -v '^Picked up' | head -n 1)"
   command -v cb >/dev/null || { echo "cb is missing" >&2; exit 1; }
   source cb --setenv --silent
   hash -r
   echo "cb:   $(java -version 2>&1 | grep -v '^Picked up' | head -n 1)"
   ```

2. Same version: call the tool directly, e.g. `java -jar build/libs/my-tool.jar`, without `source cb --setenv`.
3. Missing on the path, or another version: set the environment and call the tool in the same script, every time, because
   the environment is lost after each command:

   ```bash
   #!/usr/bin/env bash
   command -v cb >/dev/null || { echo "cb is missing" >&2; exit 1; }
   source cb --setenv --silent
   java -jar build/libs/my-tool.jar "$@"
   ```

- Do this without asking the user. Ask the user only if `cb` itself is missing, or the tool is still missing afterwards
  (e.g. to install it with `cb --install java`).
- Never use it to build or test: that is always `cb`.

## Remote build

Only if `CB_REMOTE_HOST` is set (check once per session with `printenv CB_REMOTE_HOST`), use `cb-remote`
instead of `cb`, with the same parameters, e.g. `cb-remote test --tests "UnitTest"`. It runs `cb` on the
user's remote Linux computer; output, exit code and the `build` folders are as after a local build. If the user switched
it off with `CB_REMOTE_ENABLED=false`, `cb-remote` runs `cb` locally.

- **All local files are built**, also not staged ones. Never use `-s` or `--staged` unless the user asks for it: your
  changes would be missing.
- Never set `CB_REMOTE_ENABLED` or `CB_REMOTE_HOST`, pass `--host` or change anything on the remote computer yourself: the user decides where the code goes.
- Use the local `cb` for `cb dockerBuild` (the image would stay on the remote computer).
- `CB_INTEGRATION_ENABLED`, `CB_VULNERABILITY_SCANNER_ENABLED`, `CB_VULNERABILITY_SCANNER_ABORT`, `CB_BUILD_ALWAYS_DOCKER_IMAGE`, `ENV_NAME`, `BASE_URL` and `TESTCASE` are passed on if they are set locally, otherwise the values of
  the remote computer apply. Other variables are not passed on.
- Integration tests run on the remote computer: `localhost` is that computer, not the local one.
- If the computer cannot be reached, or `cb` or `cb-remote` is missing, tell the user and use the local `cb`. A failed
  build is no reason to repeat it locally.
- The commit is empty in the build output: the git history is not copied.

## Integration tests

Only for projects with the folder `src/integration/java` (common-gradle-build 1.8.0 or newer):

- `cb` compiles the integration tests and runs checkstyle on them. It runs them only if the user has set
  `CB_INTEGRATION_ENABLED=true`; with `false` they never run, also not with `cb integration`.
- To leave them out, append ` -x integration` to `cb`; if checkstyle is left out too, append
  ` -x integration -x checkstyleIntegration`. The compile check is then
  `cb -x test -x javadoc -x htmlDependencyReport -x checkstyleMain -x checkstyleTest -x integration -x checkstyleIntegration`;
  it still compiles the integration tests.
- **Without the folder, never use `integration` or `checkstyleIntegration`**: `cb integration` would create the folder, and
  `-x` with an unknown task fails. The only exception: the user asks for help to create integration tests.
- If `-x integration` fails because the task is unknown, the project uses an older common-gradle-build: leave it out.
- When to run them and how to write them: `toolarium-java-testing`.

## Rules

- **Never release**: no `release` task or any other release task; only the user releases.
- `cb build` is not needed: `cb` does it.
- After a code change, run the full build `cb`; the codebase must have no compilation or checkstyle issues.
- Use the compile check for fast feedback while working, the full build before reporting a change as done.
- Run the single relevant test first, then the full build.
