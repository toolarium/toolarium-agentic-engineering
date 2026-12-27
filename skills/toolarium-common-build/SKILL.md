---
name: toolarium-common-build
description: Build, compile and test a project with the toolarium common-build (cb) — full build, compile check only, all tests, a single test class or method. Use whenever a project has to be built, compiled or tested.
---

# Common Build

Projects use the [toolarium common-build](https://github.com/toolarium/common-build) (`cb`), a wrapper around
Gradle, Maven and Ant. Use `cb` when it is available; `./gradlew` only as fallback.

## Commands

| Purpose | Command |
|---|---|
| Full build: compilation, Javadoc, checkstyle, all tests, coverage report | `cb` |
| Full build without a step, e.g. because it fails | `cb -x javadoc`, `cb -x checkstyleMain -x checkstyleTest` |
| Compile check only (fast: skips tests, javadoc, reports, checkstyle) | `cb -x test -x javadoc -x htmlDependencyReport -x checkstyleMain -x checkstyleTest` |
| All tests | `cb test` |
| One test class | `cb test --tests "UnitTest"` |
| One test method | `cb test --tests "UnitTest.testMethod"` |
| Build the container image locally | `cb dockerBuild`, or `CB_BUILD_ALWAYS_DOCKER_IMAGE=true` so that `cb` builds it |
| Vulnerability scan (Trivy) of dependencies and image | `CB_VULNERABILITY_SCANNER_ENABLED=true`, then `cb` |

Set the variables in the environment before the agent starts.

Results: tests in `build/reports/junit/`, coverage in `build/reports/testcoverage/` (written after every test run),
checkstyle in `build/reports/checkstyle/`.

## Rules

- **Never release**: no `release` task or any other release task; only the user releases.
- `cb build` is not needed: `cb` does it.
- After a code change, run the full build `cb`; the codebase must have no compilation or checkstyle issues.
- Use the compile check for fast feedback while working, the full build before reporting a change as done.
- Run the single relevant test first, then the full build.
