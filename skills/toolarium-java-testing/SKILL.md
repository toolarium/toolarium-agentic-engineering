---
name: toolarium-java-testing
description: Java testing standards: every code change is covered by a unit test, how to find and run the relevant test with cb, integration tests with external resources (src/integration, cb integration), Javadoc on test methods. Use when changing Java code or writing tests.
---

# Java Testing Standards

## Test Coverage

**After changing code, verify that existing unit tests cover the modified logic.** If no test covers the change, add one before considering the task complete. Check by:
1. Identifying the class/method changed
2. Finding the corresponding test class (typically `*Test.java` or `*UnitTest.java`)
3. Running the relevant test: `cb test --tests "RelevantTest"`

If a test class does not exist for the changed class, create one.

## Integration Tests

Integration tests are optional: a project has them if the folder `src/integration/java` exists. They are for tests with
external resources, e.g. a database container or an external API. All Java project types support them, also Quarkus, with
common-gradle-build 1.8.0 or newer. Commands and variables: `toolarium-common-build`.

**Running them:**
- Folder exists and the change touches code that integration tests cover: run `cb integration` after the unit tests. If
  they did not run (no Docker, not affected, or disabled by `CB_INTEGRATION_ENABLED=false`: the build is green,
  Gradle only shows the task as skipped), say so; never report "all tests passed" without them.
- Folder does not exist: never run `cb integration`, it would create the folder. The only exception: the user asks for help
  to create integration tests.

**Writing them:**
- Put them in `src/integration/java`, resources in `src/integration/resources`. The project decides whether tests with
  containers are integration tests or unit tests: follow its existing tests, and don't move them unasked.
- Declare their dependencies with `integrationImplementation` and `integrationRuntimeOnly`. The dependencies and classes of
  the unit tests are available too.
- If the external resource is missing, the integration test **fails**; it is not skipped, because a green build would
  suggest that it was tested. Use `@Testcontainers`, not `@Testcontainers(disabledWithoutDocker = true)`.

Projects with an own solution (e.g. `-Pintegration` or a task `integrationTest`): keep it until the user migrates it.

## Null Parameters

Test the null handling of public methods (rules: `toolarium-java-coding-standards`):
- An invalid `null` parameter: expect the `IllegalArgumentException` and check its message.
- An allowed `null` parameter: check the behaviour documented in the Javadoc, e.g. that the default separator is used or
  that `null` is returned.
- The exceptions of the rule: check the inherited contract (e.g. `equals(null)` returns `false`), or status 400 for a
  REST endpoint.

## Javadoc on Test Methods

All test methods must have Javadoc comments.
