---
name: toolarium-quarkus-migration
description: Migrating Quarkus services to a newer Quarkus line with common-gradle-build: how the build and cb migrate-quarkus-lts migrate, the platform part, the procedure per service and the review. The changes of each step are in a step file <from>-to-<to>.md next to this file. Use when migrating a Quarkus service, raising its Quarkus version, or reviewing a service after a migration.
---

# Quarkus Migration

How Quarkus services built with common-gradle-build are migrated to a newer Quarkus line. This file describes what is the same for every step and contains no version numbers. Each step has its own file `<from>-to-<to>.md` with its target version and its changes; read only the file of the step you need. The steps available today:

| Step | File |
|---|---|
| 3.20 LTS → 3.40 LTS | [3.20-to-3.40.md](3.20-to-3.40.md) |
| 3.40 LTS → 4.0 | [3.40-to-4.0.md](3.40-to-4.0.md) |

A service that skips a line goes through every step in between, in order; the tool chains them. Before migrating to a line that is no LTS, check its step file: the organization decides when to move there. Each step file has four parts: the platform part, the mechanical changes, the behaviour changes to check, and the search commands and review rules of that step.

## How common-gradle-build migrates

The versions are set in `gradle/build-element/base/defaults.gradle` of common-gradle-build (read the current values there); an organization config can override them:

| Property | Meaning |
|---|---|
| `quarkusPluginVersion` (`gradle.properties` of the service) | The version of the service; new projects start on `quarkusLtsVersion` |
| `defaultQuarkusPluginVersion` | The minimum version of existing services; the build raises older ones |
| `quarkusLtsVersion` | The target of `cb migrate-quarkus-lts` |

### Started by the build

Every build of a Quarkus service compares its `quarkusPluginVersion` with `defaultQuarkusPluginVersion` (`validateQuarkusVersion`):

| Service | Build |
|---|---|
| Older, on the same line | Raises `quarkusPluginVersion` in `gradle.properties` |
| On an older line, with migrations up to the line of the default | Applies the migration (also with uncommitted changes), writes `quarkus-migration.md` to the service and **stops**: review `git diff` and the report, then restart the build |
| Release build | No migration, only a warning |

Raising `defaultQuarkusPluginVersion` to a new line therefore migrates **every** older service on its next build. Raise it only after the platform part of the step is done and a reference service has been migrated and verified.

### Started by hand

One service is migrated to the LTS (`quarkusLtsVersion`) without raising `defaultQuarkusPluginVersion`:

```bash
cb migrate-quarkus-lts             # migrates to the LTS and stops for the review
cb migrate-quarkus-lts -Preport    # dry run: only writes quarkus-migration.md, changes nothing
```

On the LTS line already but on an older version, it only raises `quarkusPluginVersion`. To reach a line that is not the LTS, or to do a dry run over a whole folder of services, start the launcher directly (which `java`: see `toolarium-common-build`, "Java and other tools"). `<cgb>` is the common-gradle-build folder; `--apply` writes the changes:

```bash
java -Dstdout.encoding=UTF-8 -Dquarkus.migration.home=<cgb>/gradle/build-element/quarkus/migration <cgb>/gradle/build-element/quarkus/migration/QuarkusMigrationLauncher.java <line> --report quarkus-migration.md <service or folder>
```

See `docs/quarkus-migration.md` of common-gradle-build for all arguments.

### What the tool does and does not do

The tool **rewrites** the mechanical changes (`gradle.properties`, `build.gradle`, `application.properties`, moved classes and packages) and keeps charsets and line endings. It **reports** in `quarkus-migration.md` what needs a decision (*Action required*) and the behaviour changes to review (*To check*). It does not replace the review: the behaviour changes, the builds against the real databases and the verification remain your work. Section 2 of each step file says which changes are rewritten automatically.

## Platform part (once per organization)

Do this before any service moves to the new line. The details are in section 1 of the step file:

- **Organization libraries** that declare Quarkus-managed dependencies, or that use APIs the new line removed, are released first.
- **Version-bound dependency rules**: forces guarded by the exact platform version, e.g. `if ("$quarkusPluginVersion".toString().equals("<old version>")) { ... }`, are silently **inactive** on the new line. Do not just change the guard. Check every block against the new BOM (`cb dependencies`, the `cb` vulnerability scan):

  | Result | Action |
  |---|---|
  | The new BOM ships the fixed version or newer | Leave the block on the old guard (services still on the old line need it); remove it once no service uses the old line |
  | The new BOM still ships a vulnerable version | Add a block for the new line with a version **newer than the BOM's** |

  A force copied from the old block can **downgrade** a library the new BOM already manages at a newer version (e.g. Jackson, Netty, Micrometer, OpenTelemetry). Compare versions before forcing anything.
- **Templates and build validations of the organization config**: the templates of common-gradle-build already follow the current LTS. Only templates an organization config overrides, and its own validations of renamed or removed properties, need the changes.
- **Toolchain**: Java and Gradle versions the new line needs.

## Procedure per service

1. **Prerequisites**: the platform part of the step is done, and the prerequisites the step file lists (e.g. released libraries, database versions).
2. **Branch** and note the current state: `cb` green, number of tests. Commit or stash your own changes so the migration is one reviewable change.
3. **Migrate**: `cb migrate-quarkus-lts`, the build after `defaultQuarkusPluginVersion` was raised, or the launcher with `--apply`. Without the tool, raise `quarkusPluginVersion` and apply section 2 of the step file by hand.
4. **Review** `git diff` and `quarkus-migration.md`; work through its *Action required* items.
5. **Build**: `cb`. Fix compile errors first, then startup failures, then test failures.
6. **Work through section 3** of the step file for the areas the service uses, guided by the *To check* items and the search commands of the step file.
7. **Verify in a deployed environment** against the real databases (every database the service declares a driver for, not only the H2 tests), and check outbound TLS connections and the observability stack.
8. **Clean up and document**: delete `quarkus-migration.md`; update the README (Java and Quarkus version, changed configuration) and add a CHANGELOG entry, e.g. `- Quarkus upgraded to <version>.`

The optional Gradle task `quarkusUpdate` (`cb quarkusUpdate --stream=<line>`) runs the OpenRewrite recipes of the Quarkus migration guides. It does not know the common-build version management: review its whole diff and keep `quarkusPluginVersion` as the only version source.

## Review guidance

When reviewing a migrated Quarkus service, flag as a violation:

- a `quarkusPluginVersion` raised to a new line without the changes of the step (a raise by hand instead of the migration)
- an open *Action required* item of `quarkus-migration.md`, or the report still in the service after the review
- the violations listed in the review section of the step file for the service's line
