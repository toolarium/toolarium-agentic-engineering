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
| Full build: compilation, checkstyle, all tests | `cb` |
| Compile check only (fast: skips tests, javadoc, reports, checkstyle) | `cb -x test -x javadoc -x htmlDependencyReport -x checkstyleMain -x checkstyleTest` |
| All tests | `cb test` |
| One test class | `cb test --tests "UnitTest"` |
| One test method | `cb test --tests "UnitTest.testMethod"` |

## Rules

- After a code change, run the full build `cb`; the codebase must have no compilation or checkstyle issues.
- Use the compile check for fast feedback while working, the full build before reporting a change as done.
- Run the single relevant test first, then the full build.
