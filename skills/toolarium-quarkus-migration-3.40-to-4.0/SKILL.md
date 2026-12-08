---
name: toolarium-quarkus-migration-3.40-to-4.0
description: Migrating a Quarkus service from 3.40 LTS to 4.0: Java 21, Jackson 3, Hibernate ORM 8, renamed dependencies and properties, behaviour changes (database minimum versions, JSON defaults, HTTP, OpenTelemetry), procedure and review rules. Use when migrating to or reviewing a service on Quarkus 4.
---

# Quarkus Migration 3.40 LTS → 4.0

How a Quarkus service is migrated from the 3.40 LTS line to 4.0 (`4.0.1` at the time of writing, check the [releases](https://github.com/quarkusio/quarkus/releases) for the newest `4.0.x`). A service still on 3.20 first follows `toolarium-quarkus-migration-3.20-to-3.40`.

**4.0 is no LTS release** (the LTS lines are 3.20, 3.27, 3.33 and 3.40; 4.0.0 and 4.0.1 were released on 2026-11-25). The 4.0.1 BOM ships Hibernate ORM `8.0.0.CR2`, a candidate release. Keep production services on 3.40 until the organization decides to move, and migrate a reference service first.

It is based on the official [migration guide 4.0](https://github.com/quarkusio/quarkus/wiki/Migration-Guide-4.0); read it when an item below points into an area this guideline only summarizes.

The migration has two parts, always in this order:

1. **Platform** — the organization config (default Quarkus version, version-bound dependency rules, templates) and the **organization libraries**. Done once per organization.
2. **Service** — every Quarkus project (build, configuration, code, tests).

## 1. Platform (organization config and libraries)

### Quarkus version

```gradle
setCommonGradleProperty("defaultQuarkusPluginVersion", '4.0.1') // define the used version
```

Raising the default in `gradle/defaults.gradle` rewrites `gradle.properties` of every older project on its next build. Raise it only after all organization libraries are released for Quarkus 4 and a reference service has been migrated and verified (section 4).

### Java 21

Quarkus 4 requires **Java 21**, 25 is recommended. Java 17 is no longer supported. The platform already builds with Java 25; check only `sourceCompatibility` / `targetCompatibility` overrides below 21 in services and custom Docker base images (the templates use `eclipse-temurin:25`).

### Organization libraries — the blocker

A library compiled against Jackson 2 or Hibernate ORM 7 must be released for Quarkus 4 **before** any service can move. Jackson 3 moved to new packages (`com.fasterxml.jackson.databind` → `tools.jackson.databind`), so a library which injects or exposes an `ObjectMapper`, a `JsonNode` or a Jackson (de)serializer no longer fits the `JsonMapper` bean Quarkus produces. The 4.0 BOM still manages Jackson 2 (`com.fasterxml.jackson.core:jackson-databind` 2.21.x) next to Jackson 3 (`tools.jackson.core:jackson-databind` 3.1.x), so a library compiles and resolves, but fails at runtime when it shares Jackson objects with Quarkus.

Check every organization library a service uses:

| Library uses | Action |
|---|---|
| Jackson (`ObjectMapper`, `JsonNode`, annotations only) | Annotations only (`com.fasterxml.jackson.annotation`): unchanged. Anything else: release a Quarkus 4 version on Jackson 3 |
| Hibernate ORM API (`Session`, filters, `LockOptions`, `QueryHints`, `org.hibernate.transform`) | Release a version compiled against Hibernate ORM 8 (`compileOnly`, see `toolarium-quarkus-migration-3.20-to-3.40` (shared libraries)) |
| `io.micrometer.prometheus.*`, `io.prometheus.client.*` | Release a version on the Prometheus client 1.x API |
| Java 21 language level | Built with the platform JDK (25) already; check `sourceCompatibility` overrides below 21 |

If the organization provides a migration tool, run it on the library sources as well.

### Version-bound dependency rules

As for 3.40: the CVE forces guarded by `"$quarkusPluginVersion".toString().equals("3.40.x")` are inactive on 4.0. Re-evaluate every block against the 4.0 BOM; a force copied from 3.40 can downgrade a library the 4.0 BOM manages at a newer version (Jackson, Netty, Vert.x 5, PostgreSQL driver 42.7.14).

### Templates

| File | Change |
|---|---|
| `template/quarkus/application.properties.template` | `quarkus.hibernate-orm.sql-load-script` is deprecated (still works): move to `schema-management.init-script` / `data-management.init-script` once 4.0 is the default |
| `template/quarkus/build.gradle.template` | `quarkus-junit` (done for 3.40); no Jackson 2 coordinates |
| `template/quarkus/Dockerfile*.template` | Java 21+ runtime (`eclipse-temurin:25` already) |

## 2. Service: mechanical changes

The removed properties are flagged by Quarkus as unused and have no effect any more — a missed rename silently changes the behaviour.

### `build.gradle`

| Old | New |
|---|---|
| `io.quarkus:quarkus-junit5`, `-junit5-mockito`, `-junit5-component` | `io.quarkus:quarkus-junit`, `-junit-mockito`, `-junit-component` (relocations dropped) |
| `io.quarkus:quarkus-webjars-locator` | `io.quarkus:quarkus-web-dependency-locator` |
| `io.quarkus:quarkus-hibernate-panache-next` | `io.quarkus:quarkus-data-hibernate` |
| `io.quarkus:quarkus-hibernate-search-orm-coordination-outbox-polling` | `io.quarkus:quarkus-hibernate-search-orm-outbox-polling` |
| `io.quarkus:quarkus-test-spring` | `io.quarkus:quarkus-spring-test` |
| `com.fasterxml.jackson.core:jackson-databind` / `jackson-core` | `tools.jackson.core:jackson-databind` / `jackson-core`, without version |
| `com.fasterxml.jackson.(dataformat\|datatype\|module):*` | `tools.jackson.*:*` |
| `com.fasterxml.jackson.datatype:jackson-datatype-jsr310` / `-jdk8`, `jackson-module-parameter-names` | remove: merged into `jackson-databind` 3 |
| `com.fasterxml.jackson.core:jackson-annotations` | unchanged |
| `org.keycloak:keycloak-admin-client` | `org.keycloak:keycloak-admin-client-jackson3` |

### `application.properties`

| Old | New |
|---|---|
| `quarkus.package.type` | jar: `quarkus.package.jar.type`; native: `quarkus.native.enabled=true` |
| `quarkus.package.compress-jar`, `quarkus.package.<key>` (`add-runner-suffix`, `manifest.*`, …) | `quarkus.package.jar.compress`, `quarkus.package.jar.<key>` |
| `quarkus.package.create-appcds`, `quarkus.package.jar.appcds.*` | `quarkus.package.jar.aot.enabled` |
| `quarkus.log.<handler>.async`, `quarkus.log.console.json` | `quarkus.log.<handler>.async.enabled`, `quarkus.log.console.json.enabled` |
| `*.enable` (log handlers, Swagger UI, OpenAPI, health UI, policy enforcer) | `*.enabled` |
| `quarkus.hibernate-orm.database.generation*` | `quarkus.hibernate-orm.schema-management.*` |
| `quarkus.hibernate-orm.batch-fetch-size`, `max-fetch-depth` | `quarkus.hibernate-orm.fetch.batch-size`, `fetch.max-depth` |
| `quarkus.hibernate-orm.log.bind-param` | `quarkus.hibernate-orm.log.bind-parameters` |
| `quarkus.hibernate-orm.database.globally-quoted-identifiers=true` | `quarkus.hibernate-orm.quote-identifiers.strategy=all` |
| `quarkus.hibernate-orm.log-session-metrics` | remove; log category `org.hibernate.session.metrics` at `DEBUG` |
| `quarkus.oidc.authentication.pkce-secret` | `quarkus.oidc.authentication.state-secret` |
| `quarkus.oidc.tls.*`, `quarkus.mailer.trust-all` / `key-store*`, `quarkus.mongodb.tls-insecure` | the TLS registry (`quarkus.tls.*`, `tls-configuration-name`) |
| `quarkus.rest-client.proxy-*`, `quarkus.oidc.proxy.*`, `quarkus.redis.tcp.proxy-options.*` | a `quarkus.proxy."<name>".*` configuration, `proxy-configuration-name` |
| `quarkus.mailer.ssl` | `quarkus.mailer.tls` |
| `quarkus.micrometer.binder.vertx.match-patterns` / `ignore-patterns` | `quarkus.micrometer.binder.http-server.*` |
| `quarkus.http.ssl.certificate.key-store-key-alias` / `key-store-key-password` | `key-store-alias` / `key-store-alias-password` |
| `quarkus.grpc.server.*` | removed: gRPC runs on the HTTP server (`quarkus.http.port`, `quarkus.http.ssl.certificate.*`) |

The complete list is the *Config* section of the migration guide.

### Code

- **Jackson 3**: imports `com.fasterxml.jackson.core|databind.*` → `tools.jackson.core|databind.*`; `JsonProcessingException` → `JacksonException` and `JsonMappingException` → `DatabindException`, both unchecked now. `com.fasterxml.jackson.annotation.*` stays.
- **Jackson 3 API**: `ObjectMapper` is immutable — `configure()`, `registerModule()`, `enable()`/`disable()` on a mapper move to `JsonMapper.builder()`. `JsonSerializer` → `ValueSerializer`, `JsonDeserializer` → `ValueDeserializer`, `SerializerProvider` → `SerializationContext`; the tree model renamed methods (`fields()` → `properties()`, `asText()` → `asString()`). Follow the compiler.
- `io.quarkus.jackson.ObjectMapperCustomizer` → `JsonMapperBuilderCustomizer#customize(JsonMapper.Builder)`.
- `io.micrometer.prometheus.PrometheusMeterRegistry` → `io.micrometer.prometheusmetrics.PrometheusMeterRegistry`; `io.prometheus.client.*` (simpleclient) is gone.
- **Hibernate ORM 8**: `Session.replicate()` removed; `lock`/`refresh(Object, LockOptions)` → `lock(Object, LockMode, LockOption...)` / `refresh(Object, RefreshOption...)`; `org.hibernate.jpa.QueryHints` → `HibernateHints` / `SpecHints` / `AvailableHints`; `org.hibernate.transform` removed; `@GenericGenerator(name|strategy)` must be replaced; named mutations use `@NamedStatement`.
- `OidcTenantConfig` constructors and setters → `OidcTenantConfig.builder()`; `io.quarkus.oidc.client.OidcClientConfig` → `io.quarkus.oidc.client.runtime.OidcClientConfig.builder()`.
- SmallRye Fault Tolerance 7: `@Blocking` / `@NonBlocking` on a method guarded by `@Retry`, `@Timeout`, … fail the build — `@Asynchronous` instead of `@Blocking`, remove `@NonBlocking`.
- `@io.quarkus.arc.DefaultBean` is deprecated for removal: `@jakarta.enterprise.inject.Reserve` with `@Priority(0)`.

## 3. Service: behaviour changes to check

### Databases (Hibernate ORM 8)

The default minimum database versions rose: **PostgreSQL 16** (dialect minimum 15), **Oracle 23**, MariaDB 11.4, MySQL 8.4, SQL Server 2022, Db2 12.1. A service against an older database fails at startup. Either upgrade the database or set `quarkus.datasource.db-version` to the real version (or, as a last resort, `quarkus.hibernate-orm.database.version-check.enabled=false`). Verify the versions of every environment before the migration.

Also: stricter query result type checks, `@Column` on an embedded attribute may need `@AttributeOverride`, generated DDL differs (only the `%test` H2 schema is generated; production schemas stay with Liquibase).

### JSON (Jackson 3 defaults)

| Feature | Jackson 2 | Quarkus 4 | Old behaviour |
|---|---|---|---|
| fail on trailing tokens | false | true | `quarkus.jackson.fail-on-trailing-tokens=false` |
| fail on `null` for primitives | false | true | `quarkus.jackson.fail-on-null-for-primitives=false` |
| `@JsonView` default inclusion | true | false | `quarkus.jackson.default-view-inclusion=true` |
| getters as setters | true | false | `quarkus.jackson.use-getters-as-setters=true` |

A REST API which accepted sloppy JSON may reject requests after the upgrade; check the contract tests of the clients.

### HTTP

- `;` is no longer a query parameter delimiter (`a=1;b=2` is one parameter); `quarkus.http.use-semicolon-as-query-param-delimiter=true` restores it.
- `SseEventSink.close()` throws `IOException`.

### OpenTelemetry and metrics

- OTLP default protocol `grpc` → `http/protobuf`, default endpoint port 4317 → 4318: protocol and port must match the collector.
- Sampler default `parentbased_always_on` → `parentbased_traceidratio` with ratio **0.1** in production: only 10 % of the traces are kept. `quarkus.otel.traces.sampler=parentbased_always_on` restores it.
- Metrics and logs export are enabled by default; `quarkus.otel.traces.enabled=false` no longer creates spans (use `quarkus.otel.traces.exporter=none` for the old behaviour).
- Semantic conventions renamed, e.g. `deployment.environment` → `deployment.environment.name` (also in `quarkus.otel.resource.attributes`).
- Prometheus client 1.x: `jvm_info_total` → `jvm_total`, `http_server_requests_duration_seconds` → `http_server_requests_seconds`, counters are `Long`. Adapt dashboards and alerts.

### Further

- Logging: a named handler with a custom `format` uses it also with JSON logging enabled.
- Avro deserialization rejects untrusted classes (`quarkus.avro.trusted-classes` / `trusted-packages`).
- Elytron: with several realms the realm named `Quarkus` is the default.
- Spring Boot properties: binding by SmallRye Config mappings (kebab-case, fields written directly, unknown properties fail).

## 4. Procedure per service

If the organization config provides a migration tool, prefer it over manual edits; the steps below remain the reference for what has to change.

1. **Check the prerequisites**: every organization library the service uses is released for Quarkus 4 (section 1), the databases of all environments meet the new minimum versions (section 3).
2. **Branch** and note the current state: `cb` green, number of tests.
3. **Raise the version**: `quarkusPluginVersion = 4.0.1`, and apply section 2 (or run the organization's migration tool).
4. **Raise the organization library versions** to their Quarkus 4 releases.
5. **Build**: `cb` with Java 21+. Fix compile errors first (Jackson 3, Hibernate ORM 8), then startup failures (database version check), then test failures (Jackson 3 defaults).
6. **Work through section 3** for the areas the service uses, guided by the *Action required* and *To check* sections of the report.
7. **Verify against the real databases** and the **observability stack** (OTLP protocol and port, sampling, dashboards) in a deployed environment.
8. **Documentation**: README (Java / Quarkus version, changed configuration) and a CHANGELOG entry, e.g. `- Quarkus upgraded to 4.0.1.`

The optional Gradle task `quarkusUpdate` (`cb quarkusUpdate --stream=4.0`) runs the recipes behind the items the migration guide marks as automated (the *Config* section, Hibernate named mutations and `QueryHints`). It does not know the common-build version management — review its whole diff and keep `quarkusPluginVersion` as the only version source.

## Review guidance

When reviewing a Quarkus service on 4.0, flag as a violation:

- an import of `com.fasterxml.jackson.core.*` or `com.fasterxml.jackson.databind.*` (annotations are fine), or a Jackson 2 artifact other than `jackson-annotations`
- `ObjectMapperCustomizer`, or a mutating call on an `ObjectMapper`
- a removed property of section 2, e.g. `quarkus.package.type`, `quarkus.log.*.async=` without `.enabled`, `quarkus.hibernate-orm.batch-fetch-size`, `quarkus.mailer.ssl`, `quarkus.oidc.tls.*` other than `tls-configuration-name`
- `quarkus-junit5*` artifacts
- a datasource without a verified database version for Hibernate ORM 8 (a production database older than the defaults needs `quarkus.datasource.db-version`)
- `@Blocking` / `@NonBlocking` next to a fault tolerance annotation
- an OTLP endpoint whose port does not match the configured protocol
