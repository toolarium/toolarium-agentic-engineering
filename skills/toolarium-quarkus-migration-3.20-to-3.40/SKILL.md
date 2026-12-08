---
name: toolarium-quarkus-migration-3.20-to-3.40
description: Migrating a Quarkus service from 3.20 LTS to 3.40 LTS: platform version handling, version-bound dependency forces, shared libraries, renamed dependencies, properties and APIs, Hibernate ORM 7 and other behaviour changes, procedure and review rules. Use when migrating to or reviewing a service on Quarkus 3.40.
---

# Quarkus Migration 3.20 LTS → 3.40 LTS

How a Quarkus service is migrated from `3.20.6.2` to the 3.40 LTS line (`3.40.1.2` at the time of writing, check the [releases](https://github.com/quarkusio/quarkus/releases) for the newest `3.40.x`).

The jump crosses three LTS releases (3.20 → 3.27 → 3.33 → 3.40) and 20 minor versions. It is based on the official migration guides [3.21](https://github.com/quarkusio/quarkus/wiki/Migration-Guide-3.21) to [3.40](https://github.com/quarkusio/quarkus/wiki/Migration-Guide-3.40); read the guide of a version when an item below points into an area this guideline only summarizes.

The migration has two parts, always in this order:

1. **Platform** — the organization config (default Quarkus version, version-bound dependency rules, templates). Done once per organization.
2. **Service** — every Quarkus project (build, configuration, code, tests).

## 1. Platform (organization config)

### Quarkus version

The version is controlled centrally in `gradle/defaults.gradle`. The common-gradle-build compares `quarkusPluginVersion` of every project with `defaultQuarkusPluginVersion` and **rewrites `gradle.properties` automatically** when the project is older. Raising the default therefore raises the version of every project on its next build — only the version, none of the changes of section 2.

The platform therefore keeps `defaultQuarkusPluginVersion` on 3.20 and starts only **new** Quarkus projects on 3.40, by setting `quarkusPluginVersion` for a quarkus project whose `gradle.properties` has none yet:

```gradle
setCommonGradleProperty("defaultQuarkusPluginVersion", '3.20.6.2') // define the used version
def newProjectQuarkusPluginVersion = '3.40.1.2'
def projectGradlePropertiesFile = project.file("gradle.properties")
if ("${projectType}".toString().equals("quarkus") && (!projectGradlePropertiesFile.exists() || !projectGradlePropertiesFile.readLines().any { it.trim().startsWith("quarkusPluginVersion") })) {
    setCommonGradleProperty("quarkusPluginVersion", newProjectQuarkusPluginVersion)
    setCommonGradleProperty("quarkusPlatformVersion", newProjectQuarkusPluginVersion)
}
```

Existing services are migrated **case by case** (section 4). Raise `defaultQuarkusPluginVersion` to 3.40 only when no 3.20 service is left; until then it would bump the version of the unmigrated services without their code changes.

### Version-bound dependency rules

Dependency forces (e.g. CVE fixes) in the organization config, such as `gradle/dependency-management.gradle`, are often guarded by the exact platform version:

```gradle
if ("$quarkusPluginVersion".toString().equals("3.20.6.2")) { ... }
```

On 3.40 these blocks are silently **inactive**. Do not simply change the guard to the new version. Re-evaluate every block against the new BOM (`./gradlew dependencies`, the `cb` vulnerability scan):

| Result | Action |
|---|---|
| The 3.40 BOM ships the fixed version or newer | Leave the block on the old guard (projects still on 3.20 need it) and note its removal once no project uses 3.20 any more |
| The 3.40 BOM still ships a vulnerable version | Add a block for the 3.40 line with a version **newer than the BOM's** |

A force copied over from the 3.20 block can **downgrade** a library the 3.40 BOM already manages at a newer version (e.g. Jackson, Netty, Micrometer, OpenTelemetry). Compare versions before forcing anything.

### Shared libraries

A library which declares a Quarkus-managed dependency itself breaks every service using it once the platform moves. Typical cases:

| Case | Problem | Fix |
|---|---|---|
| a library declaring `implementation 'org.hibernate:hibernate-core:6.2.x'` (the legacy group id) | Hibernate 7 (`org.hibernate.orm:hibernate-core`) provides the same capability, the build fails: `Cannot select module with conflict on capability 'org.hibernate:hibernate-core'` | Declare it `compileOnly "org.hibernate.orm:hibernate-core:<version of the 3.20 BOM>"`: Quarkus provides Hibernate at runtime. Release the library and raise its version before migrating any service |
| a library pinning a Quarkus-managed version (e.g. `io.smallrye.config:smallrye-config`) | Not blocking: the enforced Quarkus BOM of the service overrides the version | Align or drop the pin with the next release |

A library must declare a dependency the Quarkus platform manages as `compileOnly`, never as `implementation` with its own version. Check every organization library for this before the platform release.

### Templates and build validation

Update the project templates so new projects start on the 3.40 conventions:

| File | Change |
|---|---|
| `template/quarkus/build.gradle.template` | `quarkus-junit5` → `quarkus-junit`, `quarkus-junit5-mockito` → `quarkus-junit-mockito` |
| `template/quarkus/application.properties.template` | `quarkus.hibernate-orm.database.generation` → `quarkus.hibernate-orm.schema-management.strategy` |
| organization build validations | Review every validation that checks a property renamed or removed below (e.g. `quarkus.datasource.jdbc.enable-metrics`, removed in 3.30) |

### Toolchain

- **Java**: 17 is still the minimum, 21 and 25 are supported; the AOT cache (JEP 514) needs Java 25. The platform builds with **Java 25** (`java = 25` in `conf/tool-version-default.properties`, the bytecode level follows the JDK `cb` runs on). Quarkus 3.20 is not documented for Java 25: a 3.20 service which fails to build or start on Java 25 is a reason to migrate it next.
- **Gradle**: Quarkus 3.40 is built and documented against Gradle 9.7, 3.20 against 8.13. Verify the Gradle version the common-build uses with the reference service; upgrade it when the Quarkus Gradle plugin fails or warns.

## 2. Service: mechanical changes

These are renames with a direct replacement. The deprecated property names mostly still work, but are migrated in the same step.

### `build.gradle`

| Old | New | Since |
|---|---|---|
| `io.quarkus:quarkus-junit5` | `io.quarkus:quarkus-junit` | 3.31 (JUnit 6) |
| `io.quarkus:quarkus-junit5-mockito` | `io.quarkus:quarkus-junit-mockito` | 3.31 |
| `io.quarkus:quarkus-junit5-component` | `io.quarkus:quarkus-junit-component` | 3.31 |
| `org.hibernate.orm:hibernate-jpamodelgen` (annotation processor) | `org.hibernate.orm:hibernate-processor` | 3.24 |
| `org.lz4:lz4-java` (in excludes / direct deps) | `at.yawk.lz4:lz4-java` | 3.31 |
| `quarkus-hibernate-panache-next` | `quarkus-data-hibernate` | 3.37 |
| `quarkus-smallrye-metrics` | removed — use `quarkus-micrometer` | 3.31 |
| `quarkus-jdbc-derby` | removed | 3.30 |

Stork is no longer pulled in by the REST client (3.22): declare `quarkus-smallrye-stork` explicitly if it is used.

### `application.properties`

| Old | New | Since |
|---|---|---|
| `quarkus.hibernate-orm.database.generation` | `quarkus.hibernate-orm.schema-management.strategy` | 3.23 |
| `quarkus.hibernate-orm.database.generation.create-schemas` | `quarkus.hibernate-orm.schema-management.create-schemas` | 3.23 |
| `quarkus.hibernate-orm.database.generation.halt-on-error` | `quarkus.hibernate-orm.schema-management.halt-on-error` | 3.23 |
| `quarkus.log.*.enable`, `quarkus.smallrye-health.ui.enable`, `quarkus.swagger-ui.enable`, `quarkus.smallrye-openapi.enable`, … | same key ending with `.enabled` | 3.26 |
| `quarkus.http.cors=true` | `quarkus.http.cors.enabled=true` (old key **removed**) | 3.28 |
| `quarkus.datasource.jdbc.enable-metrics` | `quarkus.datasource.jdbc.metrics.enabled` (old key **removed**) | 3.30 |
| `quarkus.https.port` / `quarkus.https.test-port` | `quarkus.http.ssl-port` / `quarkus.http.test-ssl-port` (old keys **removed**) | 3.31 |
| `quarkus.test.native-image-profile` | `quarkus.test.integration-test-profile` (old key **removed**) | 3.23 |
| `quarkus.hibernate-orm.dialect.storage-engine` | `quarkus.hibernate-orm.dialect.mysql.storage-engine` / `.mariadb.` | 3.26 |

The datasource-level `%prod.quarkus.datasource.metrics.enabled=true` from `toolarium-quarkus-application-properties` is unaffected.

### Code

| Old | New | Since |
|---|---|---|
| `io.quarkus.test.junit.mockito.InjectMock` | `io.quarkus.test.InjectMock` (old one **removed**) | 3.23 |
| `QuarkusTransaction.isActive()` | `QuarkusTransaction.getStatus()` | 3.22 |
| Hibernate `Session.save/update/saveOrUpdate/delete/get/load` | `persist` / `merge` / `remove` / `find` / `getReference` | 3.24 |
| `@org.hibernate.annotations.Where` / `@WhereJoinTable` | `@SQLRestriction` / `@SQLJoinTableRestriction` | 3.24 |
| `@org.hibernate.annotations.Table`, `@Index`, `@IndexColumn`, `@OrderBy` | JPA `@Table`, `@Index`, `@OrderColumn`, `@SQLOrder` | 3.24 |
| `@org.hibernate.annotations.Columns` | removed | 3.35 |
| `@JdbcType(<internal type>)` | `@JdbcTypeCode(SqlTypes.X)` | 3.24 |
| `System.getProperty("quarkus.http.port")` / `"test.url"` in tests | `ConfigProvider.getConfig()` or inject `io.quarkus.vertx.http.HttpServer` | 3.31 |
| `io.quarkus.tls.runtime.KeyStoreProvider` / `TrustStoreProvider` | `io.quarkus.tls.KeyStoreProvider` / `TrustStoreProvider` | 3.36 |

When replacing `update`/`saveOrUpdate` with `merge`: continue with the **returned** instance, the argument stays detached.

## 3. Service: behaviour changes to check

Nothing here fails at compile time — each item needs a look at the code or the configuration, and a test.

### Hibernate ORM 6.6 → 7.4

The largest part of the migration. See the Hibernate migration guides [7.0](https://docs.jboss.org/hibernate/orm/7.0/migration-guide/migration-guide.html), [7.1](https://docs.jboss.org/hibernate/orm/7.1/migration-guide/migration-guide.html), [7.2](https://docs.hibernate.org/orm/7.2/migration-guide/), [7.3](https://docs.hibernate.org/orm/7.3/migration-guide/), [7.4](https://docs.hibernate.org/orm/7.4/migration-guide/).

- **Misplaced mapping annotations now fail at startup** instead of being ignored, e.g. a converter on `@Id` / `@Version` / an association, conflicting `@Basic` / `@ManyToOne`.
- **Ambiguous queries are rejected**: an HQL without `select` but with a non-fetch join (`from Person p left join p.address`) must get an explicit `select` or `join fetch`.
- **Native queries return `java.time` types** instead of `java.sql` types for date/time columns when no result type is given — check every `createNativeQuery` that casts a result to `Timestamp` / `Date`.
- **`getSingleResult()` / `getSingleResultOrNull()` always throw** when more than one row is found (no silent de-duplication any more).
- **Timeout exceptions**: when the transaction is marked for rollback, a `PersistenceException` is thrown instead of `QueryTimeoutException` / `LockTimeoutException` — check `catch` blocks for those types.
- **Pagination with a collection fetch** is now applied in SQL; `org.hibernate.limitInMemory` restores the old behaviour.
- **Oracle**: HQL `current date` / `local date` translate to `trunc(current_date)` (time part zeroed).
- **Custom Hibernate components** (`UserType`, `JdbcType`, `JavaType`, `IdentifierGenerator`, …) can no longer be CDI beans; look up beans lazily via `Arc.container().instance(...)`.
- **`StatelessSession`** ignores `quarkus.hibernate-orm.jdbc.statement-batch-size`; use `insertMultiple()` etc.
- **Hibernate starts without entities** (3.29) as soon as the extension is on the classpath and a datasource is configured, and schema actions incl. `import.sql` run as well (3.37). A deactivated persistence unit (`quarkus.hibernate-orm.active=false`) with an injected `Session` / `EntityManager` now fails at startup.

**DDL differences** — they only matter where Hibernate generates the schema (the `%test` H2 schema with `schema-management.strategy=drop-and-create`). Production schemas are owned by Liquibase and are not changed, but the generated test schema then differs from production:

- `@Version`, `@CreationTimestamp` and `@UpdateTimestamp` columns become `NOT NULL`.
- Oracle: `float` / `double` → `binary_float` / `binary_double`; different default sub-second precision for timestamps.
- Basic arrays (`String[]`) are mapped to real array types.
- Quoting of identifiers was fixed — custom H2 init scripts may have to drop quotes.

**Minimum database versions** rise to the oldest vendor-supported version; notably **PostgreSQL 14** (3.37). The startup version check (3.25) fails when `quarkus.datasource.db-version` is set lower than the real database.

### JSON stored in the database (3.26)

A service that **customizes the REST `ObjectMapper`** (an `ObjectMapperCustomizer`, `quarkus.jackson.*` settings) **and** maps JSON into a column (`@JdbcTypeCode(SqlTypes.JSON)`) fails at startup. Decide explicitly:

- the customization does not affect the stored format → `quarkus.hibernate-orm.mapping.format.global=ignore`
- otherwise → a `@JsonFormat` `FormatMapper` bean delegating to the injected `ObjectMapper` (see the 3.26 migration guide), to keep the stored format stable.

### Datasource pool (3.31)

The default `max-size` rose from 20 to 50. Services following `toolarium-quarkus-application-properties` set `%prod.quarkus.datasource.jdbc.max-size=${DATABASE_JDBC_MAXSIZE:10}` explicitly and are not affected. **Flag a service without an explicit `max-size`**: it now opens up to 50 sessions per pod.

### Security and HTTP

- **TLS 1.3 only by default** in the TLS registry (3.31). A connection configured through the TLS registry to a peer that only speaks TLS 1.2 fails the handshake. Test every outbound TLS connection of the service; where TLS 1.2 is still required, set `quarkus.tls.protocols=TLSv1.3,TLSv1.2` (or on the named TLS configuration) and document why.
- **Security interceptors run before transaction interceptors** (3.31): a `@PermissionChecker` that relies on the transaction of a `@Transactional` endpoint needs its own `@Transactional`.
- **Elytron properties-file realm**: the default hash algorithm changed from `md5` to `sha512` (3.30). Only relevant with hashed user files (`quarkus.security.users.file.plain-text=false`); re-hash the passwords or set the algorithm explicitly.
- **Host header validation** (3.38): when `quarkus.http.host` is `localhost` / `127.0.0.1` / `[::1]`, requests with another `Host` header are answered with 400. Services bound to `0.0.0.0` (the container default) are not affected.
- **Management interface CORS** (3.35) must be configured separately under `quarkus.management.cors.*`.

### Quarkus REST (only with `quarkus-rest*`, not with the classic `quarkus-resteasy*`)

- `@Transactional` no longer forces a worker thread (3.35): an endpoint returning `Uni<T>` that blocks needs `@Blocking`.
- `@JsonView` on a parameter now only controls deserialization, the method-level one only serialization (3.21).
- Multipart `FileUpload#fileName()` is sanitized and can return `null` (3.38).
- The REST Data Panache modules only work with `quarkus-rest*` (3.22).

### CDI / ArC (3.37)

Method-level interceptor bindings on **`default` interface methods** (e.g. `@Transactional`) are now applied — they were silently ignored before. Check every interface with annotated default methods: transactions or security checks may suddenly become active.

### Metrics (3.34)

Registering the **same meter name with different tag keys** now throws in the Prometheus registry; before, the second meter was silently dropped. Check every manual `MeterRegistry` registration (`Counter.builder`, `Gauge.builder`, `Timer.builder`) for a name reused with a different tag set — it now fails at runtime, typically only on the code path that registers the second variant.

### OpenTelemetry (3.25, 3.30, 3.38)

Semantic convention attributes were renamed (e.g. `messaging.kafka.consumer.group` → `messaging.consumer.group.name`, `code.function` → `code.function.name`), `jvm.system.cpu.utilization` was replaced by `jvm.cpu.recent_utilization`, `LateBoundSpanProcessor` was removed. Adapt dashboards and alerts that use the old names.

### Tests

- **JUnit 6** (3.31) — review JUnit 5 extensions and deprecated APIs.
- **REST Assured 6** (3.35), **Testcontainers 2** (3.31, artifacts and packages renamed).
- `@QuarkusIntegrationTest`: `QuarkusTestProfile#getConfigOverrides` now has priority over `QuarkusTestResourceLifecycleManager#start()` (3.38).
- Gradle: `testNative` and `quarkusIntTest` no longer depend on `test` (3.22); `quarkusDev` / `quarkusRun` run in the project root (3.26.2).
- Kafka Dev Services default to `upstream-kafka-native` instead of Redpanda (3.35); `quarkus.kafka.devservices.provider=redpanda` restores it.

## 4. Procedure per service

If the organization config provides a migration tool, prefer it over manual edits; the manual steps below remain the reference for what has to change.

1. **Branch** and note the current state: `cb` green, number of tests.
2. **Raise the version** in `gradle.properties` (`quarkusPluginVersion = 3.40.1.2`).
3. **Apply the mechanical changes** of section 2. Find candidates with:
   ```bash
   grep -rnE "quarkus-junit5|hibernate-jpamodelgen|org\.lz4|smallrye-metrics|panache-next" build.gradle
   grep -rnE "database\.generation|\.enable[ =]|quarkus\.http\.cors[ =]|jdbc\.enable-metrics|quarkus\.https\.|native-image-profile|storage-engine" src/main/resources
   grep -rnE "junit\.mockito\.InjectMock|isActive\(\)|session\.(save|update|saveOrUpdate|delete|load|get)\(|annotations\.(Where|Table|Index|IndexColumn|OrderBy|Columns)\b|System\.getProperty\(\"(quarkus\.http|test\.url)" src
   ```
4. **Build**: `cb`. Fix compile errors first, then startup failures (mapping validation, JSON format mapper, inactive persistence units), then test failures.
5. **Work through section 3** for the areas the service uses. Find candidates with:
   ```bash
   grep -rnE "createNativeQuery|getSingleResult|QueryTimeoutException|LockTimeoutException|setMaxResults|current date" src/main
   grep -rnE "ObjectMapperCustomizer|SqlTypes\.JSON|@PermissionChecker|Counter\.builder|Gauge\.builder|Timer\.builder|quarkus\.tls|quarkus\.http\.host" src/main
   grep -rnE "default .*\(" --include=*.java src/main | grep -B1 "@Transactional"
   grep -n "jdbc.max-size" src/main/resources/application.properties
   ```
6. **Verify against the real databases** — every database the service declares a driver for (PostgreSQL and/or Oracle), not only the H2 tests: startup, Liquibase validation, the full test suite and, where present, the performance suite.
7. **Verify outbound TLS** connections (REST clients, Kafka, the database) in a deployed environment.
8. **Documentation**: README (Java / Quarkus version, changed configuration) and a CHANGELOG entry, e.g. `- Quarkus upgraded to 3.40.1.2 (LTS).`

The optional Gradle task `quarkusUpdate` (`cb quarkusUpdate --stream=3.40`) runs the OpenRewrite recipes behind the items marked :gear: in the migration guides. It does not know the common-build version management — review its whole diff and keep `quarkusPluginVersion` as the only version source.

## Review guidance

When reviewing a Quarkus service on 3.40, flag as a violation:

- a removed property (`quarkus.http.cors=`, `quarkus.datasource.jdbc.enable-metrics`, `quarkus.https.port`, `quarkus.test.native-image-profile`) or a deprecated one (`database.generation`, `*.enable`)
- `quarkus-junit5*` artifacts or `io.quarkus.test.junit.mockito.InjectMock`
- a missing explicit `%prod.quarkus.datasource.jdbc.max-size` (the default is now 50)
- `quarkus.tls.protocols` including `TLSv1.2` without a comment naming the peer that requires it
- a version-guarded force in the organization config or the project that targets a version **older** than the one managed by the 3.40 BOM
