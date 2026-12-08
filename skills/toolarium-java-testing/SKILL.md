---
name: toolarium-java-testing
description: Java testing standards: every code change is covered by a unit test, how to find and run the relevant test with cb, Javadoc on test methods. Use when changing Java code or writing tests.
---

# Java Testing Standards

## Test Coverage

**After changing code, verify that existing unit tests cover the modified logic.** If no test covers the change, add one before considering the task complete. Check by:
1. Identifying the class/method changed
2. Finding the corresponding test class (typically `*Test.java` or `*UnitTest.java`)
3. Running the relevant test: `cb test --tests "RelevantTest"`

If a test class does not exist for the changed class, create one.

## Javadoc on Test Methods

All test methods must have Javadoc comments.
