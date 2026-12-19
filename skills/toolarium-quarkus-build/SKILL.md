---
name: toolarium-quarkus-build
description: Quarkus build conventions: quarkusPluginVersion in gradle.properties and how it is raised (only by migration), mandatory Micrometer/Prometheus metrics dependencies. Use when changing build.gradle or gradle.properties of a Quarkus service, or reviewing one.
---

# Quarkus Build

## Version

The Quarkus version is defined as `quarkusPluginVersion` in `gradle.properties`:

```properties
# gradle.properties
quarkusPluginVersion=3.40.2.1
```

A new project starts on the current LTS (`quarkusLtsVersion` of common-gradle-build, unless the organization config sets another version). An existing service keeps its version until it is migrated (see `toolarium-quarkus-migration`): with `cb migrate-quarkus-lts`, or by the build once `defaultQuarkusPluginVersion` is raised to a newer line. Do not raise `quarkusPluginVersion` to a new line by hand without the migration. Within the same line the build raises an older `quarkusPluginVersion` to `defaultQuarkusPluginVersion` on its next build.

## Dependencies

All Quarkus dependencies are managed inside `build.gradle`.

### Metrics

Mandatory for **every** Quarkus service, not only for one with a database:

```groovy
    // metrics
    implementation "io.quarkus:quarkus-micrometer"
    implementation "io.quarkus:quarkus-micrometer-registry-prometheus"
```

`quarkus-micrometer` is the metrics extension itself, `quarkus-micrometer-registry-prometheus` exports the meters on the Prometheus endpoint. Without them a service publishes no metric at all, and the pool metrics enabled by `%prod.quarkus.datasource.metrics.enabled` (see `toolarium-quarkus-application-properties`) are collected but never exported.

They belong into the metrics section of the dependencies, as defined by the `build.gradle.template` of the organization config. When reviewing a Quarkus service, flag either dependency as missing.

Note that `quarkus-micrometer-registry-prometheus` already brings `quarkus-micrometer` transitively — a service which declares only the registry works, but both are written, so the two concerns stay visible and a registry change does not silently drop the extension.

An organization build may add missing entries automatically and break the build for review; the review stays responsible for the presence.
