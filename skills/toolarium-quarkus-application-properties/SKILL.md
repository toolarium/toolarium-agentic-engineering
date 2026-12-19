---
name: toolarium-quarkus-application-properties
description: Mandatory Quarkus application.properties settings: datasource pool (sizes, lifetime, validation, timeouts), vendor socket timeouts for Oracle/PostgreSQL, pool metrics, graceful shutdown with Kubernetes grace period, thread pools, REST client pool and timeouts, no rotation of the test log file on boot, TLS trust-all only in dev. Use when creating or reviewing application.properties of a Quarkus service.
---

# Quarkus Application Properties

When reviewing or creating Quarkus services, the following settings must always be properly configured and overridable via environment variables.

## Database Connection Pool

Always verify when a database is used:
```properties
%prod.quarkus.datasource.jdbc.max-size=${DATABASE_JDBC_MAXSIZE:10}
```

The explicit value matters: the Agroal default is `20` up to Quarkus 3.30 and `50` since 3.31. A service without the entry silently holds up to 50 database sessions per pod after the upgrade — flag a missing `max-size` as a configuration error.

### Connection Lifetime and Validation

The following settings are mandatory for every service with a database. They are portable and apply to both Oracle and PostgreSQL:

```properties
# Portable — applies to Oracle and PostgreSQL
%prod.quarkus.datasource.jdbc.initial-size=${DATABASE_JDBC_INITIALSIZE:2}
%prod.quarkus.datasource.jdbc.min-size=${DATABASE_JDBC_MINSIZE:2}
%prod.quarkus.datasource.jdbc.max-lifetime=${DATABASE_JDBC_MAX_LIFETIME:30M}
%prod.quarkus.datasource.jdbc.background-validation-interval=${DATABASE_JDBC_BACKGROUND_VALIDATION_INTERVAL:1M}
#%prod.quarkus.datasource.jdbc.foreground-validation-interval=${DATABASE_JDBC_FOREGROUND_VALIDATION_INTERVAL:10S}
%prod.quarkus.datasource.jdbc.acquisition-timeout=${DATABASE_JDBC_ACQUISITION_TIMEOUT:5S}
%prod.quarkus.datasource.jdbc.leak-detection-interval=${DATABASE_JDBC_LEAK_DETECTION_INTERVAL:2M}
%prod.quarkus.datasource.jdbc.idle-removal-interval=${DATABASE_JDBC_IDLE_REMOVAL_INTERVAL:5M}
%prod.quarkus.transaction-manager.default-transaction-timeout=${TRANSACTION_DEFAULT_TIMEOUT:30S}
```

`default-transaction-timeout` is set to `30S`, below the Narayana default of 60 seconds, so a hung transaction releases its connection and worker thread earlier. A service whose slowest legitimate transaction exceeds it — a bulk import, a large report — must raise `TRANSACTION_DEFAULT_TIMEOUT` for its environment instead of failing. Check this when reviewing a service with long running batches.

There is deliberately **no** `validation-query-sql`: without it Agroal validates with `Connection.isValid()`, the JDBC ping every driver implements natively, with no parse and no cursor.

Never hardcode the value — every setting is overridable by an environment variable with a default, like `%prod.quarkus.datasource.jdbc.max-size` above. Flag a hardcoded value as a configuration error. The only exception is `metrics.enabled` below: it is a **build time** setting, resolved when the service is built, so an environment variable could not override it at runtime.

They carry the `%prod.` prefix like the rest of the production datasource configuration: only production talks to a real remote database, the `%test.` profile runs on an in-memory H2 and the `%dev.` profile on a local database.

| Setting | Purpose |
|---|---|
| `initial-size` / `min-size` | Keep a warm pool. Agroal starts with an empty pool (`initial-size` has no default, `min-size` defaults to `0`) and reaps idle connections after `idle-removal-interval` (`5M`), so the first request after a quiet period pays tcp, tls and database authentication. Both are needed: `initial-size` alone only warms the startup. Every kept connection is a permanently held database session per pod, so keep the value small — flag a large `min-size` as a risk for the session budget of the database. |
| `idle-removal-interval=5M` | Removes the connections above `min-size` after this interval. Kept on the Agroal default and only made overridable, so the pool settings are visible in one place. |
| `max-lifetime=30M` | Recycles connections before firewalls, load balancers or the database itself drop them silently. |
| `background-validation-interval=1M` | Validates idle pooled connections in the background and evicts broken ones. |
| `foreground-validation-interval` | Optional, added as a comment. Validates a connection on borrow if it has not been checked within this window; the background validation covers the normal case. Remove the comment character when a service needs the check on borrow. |
| `acquisition-timeout=5S` | Fails fast instead of blocking a request thread when the pool is exhausted. |
| `leak-detection-interval=2M` | Reports connections held longer than this interval, exposing leaks in application code. |

### Vendor-Specific Socket Timeouts

Half-open sockets (network drop without a TCP FIN/RST) cannot be detected by pool validation alone — a JDBC read blocks forever. Add a driver-level socket read timeout per database profile:

```properties
# Vendor-specific
%prod.quarkus.datasource.jdbc.additional-jdbc-properties."oracle.net.CONNECT_TIMEOUT"=${DATABASE_JDBC_ORACLE_CONNECT_TIMEOUT:5000}
%prod.quarkus.datasource.jdbc.additional-jdbc-properties."oracle.jdbc.ReadTimeout"=${DATABASE_JDBC_ORACLE_READ_TIMEOUT:30000}
%prod.quarkus.datasource.jdbc.additional-jdbc-properties."oracle.jdbc.implicitStatementCacheSize"=${DATABASE_JDBC_ORACLE_STATEMENT_CACHE_SIZE:20}
%prod.quarkus.datasource.jdbc.additional-jdbc-properties."oracle.jdbc.diagnostic.enableDiagnoseFirstFailure"=${DATABASE_JDBC_ORACLE_DIAGNOSE_FIRST_FAILURE:false}
%prod.quarkus.datasource.jdbc.additional-jdbc-properties.socketTimeout=${DATABASE_JDBC_POSTGRES_SOCKET_TIMEOUT:30}
```

A driver property name with a dot is **quoted** as one map key (`additional-jdbc-properties."oracle.jdbc.ReadTimeout"`). Unquoted it only maps on the default datasource: on a named datasource (`quarkus.datasource.<name>.jdbc...`) the key can not be split unambiguously, Quarkus reports it as unknown and the timeout is dropped silently. Flag an unquoted dotted key as a defect; a name without a dot such as `socketTimeout` needs no quotes.

Note the different units of the socket read timeout: the Oracle driver expects **milliseconds** (`30000`), the PostgreSQL driver expects **seconds** (`30`).

`oracle.net.CONNECT_TIMEOUT` is lowered from the driver default of `20000` ms, which outlives the `acquisition-timeout` of the pool: the caller waiting for a new connection has given up long before the driver stops dialling a dead listener. Note that `oracle.net.OUTBOUND_CONNECT_TIMEOUT` defaults to `0`, unbounded, and applies per address in RAC / failover setups.

`implicitStatementCacheSize` enables the Oracle statement cache, which is **off** in the driver (default `0`), while the PostgreSQL driver caches by default (`preparedStatementCacheQueries` `256`). It saves a soft parse and a cursor creation per prepared statement. Every cached statement holds an open cursor of the session, so the value has to stay within the `OPEN_CURSORS` budget of the database — flag a large value (100+) as a risk of `ORA-01000`.

`oracle.jdbc.diagnostic.enableDiagnoseFirstFailure` switches off Diagnose First Failure, which is **on** in the driver since 21c: on the first error the driver writes its buffered diagnostic log records into the log, which floods it and can expose SQL details. It is a connection property of the driver (`OracleConnection.CONNECTION_PROPERTY_ENABLE_DIAGNOSE_FIRST_FAILURE`), so it is set here and not as a JVM `-D` system property in the container image or deployment. Set `DATABASE_JDBC_ORACLE_DIAGNOSE_FIRST_FAILURE=true` only for troubleshooting.

Both entries stay below `%prod.` and are **not** put into a `%oracle.` / `%postgres.` profile: unless the service activates a vendor profile, such an entry would never apply. The same `application.properties` serves the Oracle and the PostgreSQL build, so keeping both entries below `%prod.` avoids a manual adaptation per build — the entry that does not belong to the active driver is ignored by it. Add an entry only for a vendor whose JDBC driver the service declares in `build.gradle`.

Only the socket timeout is vendor-specific — never split the portable settings above per vendor.

### Pool Metrics

Mandatory for every service with a database. It is written **after the last `%prod.quarkus.datasource.jdbc...` entry**, so it closes the datasource block behind the vendor-specific entries above:

```properties
%prod.quarkus.datasource.metrics.enabled=true
```

Without it the pool is invisible in production: `acquisition-timeout`, `leak-detection-interval` and `max-size` above are all tuned blind. With it Agroal exports `agroal.active.count`, `agroal.available.count`, `agroal.awaiting.count`, `agroal.blocking.time.{average,max,total}`, `agroal.acquire.count`, `agroal.creation.time.*`, `agroal.leak.detection.count`, `agroal.invalid.count`, `agroal.reap.count`, `agroal.flush.count` and `agroal.max.used.count`.

The setting defaults to **`false`** (`DataSourcesBuildTimeConfig.metricsEnabled`, `@WithDefault("false")`), and **adding Micrometer and the Prometheus registry does not change that** — no extension raises the default. `AgroalMetricsProcessor` registers the metrics only when it is on, so a service without this entry exports nothing, however complete its metrics setup is otherwise. Flag its absence in a service with a database as a configuration error.

It requires the metrics extension in `build.gradle`, otherwise the metrics are collected but never exported:

```groovy
// metrics
implementation "io.quarkus:quarkus-micrometer"
implementation "io.quarkus:quarkus-micrometer-registry-prometheus"
```

Do **not** write `%prod.quarkus.datasource.jdbc.metrics.enabled`: it is the per-datasource opt *out* of the switch above (`Optional<Boolean>`, no default — unset means enabled), so setting it to `true` changes nothing, and setting it alone, without `metrics.enabled`, exports nothing. It belongs in a service only to exclude a single datasource.

Up to Quarkus 3.29 the key was `quarkus.datasource.jdbc.enable-metrics`; it was removed in 3.30. Flag `jdbc.enable-metrics` in a service on 3.30 or newer as a configuration error: the key is unknown and ignored, so a datasource meant to be excluded is exported again. The 3.20 to 3.40 migration renames it (see `toolarium-quarkus-migration`, step 3.20 → 3.40).

The `%prod.` prefix applies although this is a build time setting: a production build runs with the `prod` profile, the same way `%prod.quarkus.datasource.db-kind` has always been resolved.

When reviewing a Quarkus service with a database, flag any missing portable setting, any missing socket timeout for a JDBC driver the service declares, a missing `metrics.enabled`, and any hardcoded value as a configuration error.

An organization build may add missing entries automatically and break the build for review. It cannot judge the values: a hardcoded value has to be caught in the review.

## Graceful Shutdown

Mandatory for every Quarkus service. It is written behind the last `%prod.` entry:

```properties
%prod.quarkus.shutdown.delay-enabled=true
%prod.quarkus.shutdown.delay=${SHUTDOWN_DELAY:10S}
%prod.quarkus.shutdown.timeout=${SHUTDOWN_TIMEOUT:30S}
```

On SIGTERM Quarkus first runs the pre-shutdown phase: for `delay` it keeps serving requests while the built-in `ShutdownReadinessCheck` of `quarkus-smallrye-health` reports readiness DOWN. Then it stops accepting requests and gives the in-flight ones up to `timeout` to finish. Without these settings the service exits immediately and every request in flight is cut off.

In Kubernetes the delay is what protects the traffic, not the readiness probe: on termination the pod is removed from the service endpoints right away, and the delay covers the time until kube-proxy and the ingress have dropped it. The readiness probe alone would react far too late (`periodSeconds` × `failureThreshold` = 30s with the platform defaults).

- **The `%prod.` prefix is required.** Quarkus skips `delay` and `timeout` only in dev mode, not in test mode: unprefixed, every `@QuarkusTest` application waits for the delay on its shutdown.
- **`delay-enabled` is a build time setting** and therefore a literal, an environment variable can not override it. Without it `delay` has no effect.
- **The pod has to wait for it.** `delay` + `timeout` plus margin for the rest of the shutdown (e.g. closing the datasource pool) must stay below `terminationGracePeriodSeconds` of the Deployment, otherwise kubelet sends SIGKILL in the middle of the shutdown — the Kubernetes default of 30s is below the 40s budget above. Kubernetes templates that support it set it behind `restartPolicy`, e.g. from a build property such as `kubernetesTerminationGraceperiodSeconds`:

```yaml
      restartPolicy: Always
      terminationGracePeriodSeconds: @@KUBERNETES_TERMINATION_GRACEPERIOD_SECONDS@@
```

A service which raises `SHUTDOWN_DELAY` or `SHUTDOWN_TIMEOUT` in its deployment has to raise `kubernetesTerminationGraceperiodSeconds` along with it. When reviewing a Quarkus service, flag a missing entry, a missing `%prod.` prefix, and a `terminationGracePeriodSeconds` that does not exceed `delay` + `timeout` as a configuration error.

An organization build may add the missing entries to `application.properties` automatically. A service which maintains its own Deployment in `src/main/kubernetes` has to set `terminationGracePeriodSeconds` there itself — flag it as a configuration error when it is missing.

## Thread Pool Settings

Must always be set:
```properties
quarkus.thread-pool.max-threads=${THREAD_POOL_MAX_THREADS:200}
quarkus.thread-pool.core-threads=${THREAD_POOL_CORE_THREADS:50}
quarkus.http.io-threads=${HTTP_IO_THREADS:10}
```

## Global REST Client Connection Pool

Set if REST clients are used:
```properties
quarkus.rest-client.connection-pool-size=${REST_CLIENT_CONNECTION_POOL_SIZE:50}
```

## Test Log File

A service which writes a log file in its tests (`%test.quarkus.log.file.*`) keeps one test log file: Quarkus
rotates the log file on every start by default, and a test run starts Quarkus several times. Add it after the
other `%test.quarkus.log.file.*` lines:

```properties
%test.quarkus.log.file.rotation.rotate-on-boot = false
```

When reviewing `application.properties`, flag a `%test.quarkus.log.file.*` configuration without this line.

## TLS Trust-All (Dev Profile Only)

`quarkus.tls.trust-all=true` is only permitted in the `%dev` profile for local development. Add it once in `application.properties`:

```properties
%dev.quarkus.tls.trust-all=true
```

**Never** allow it without the `%dev.` prefix — that would disable certificate validation in all environments including production.

When reviewing `application.properties`, flag any occurrence of `quarkus.tls.trust-all=true` that is not prefixed with `%dev.` as a critical security violation.

## Per REST Client Settings

For every REST client defined in `application.properties`, the `connect-timeout` and `read-timeout` must be properly set and overridable by environment variable:
```properties
%prod.quarkus.rest-client."my-rest-client".url=${MY_REST_CLIENT_URL}
%prod.quarkus.rest-client."my-rest-client".connect-timeout=${MY_REST_CLIENT_CONNECT_TIMEOUT:5000}
%prod.quarkus.rest-client."my-rest-client".read-timeout=${MY_REST_CLIENT_READ_TIMEOUT:10000}
```

Never write `my-rest-client/mp-rest/connect-timeout` / `read-timeout`: Quarkus ignores these keys and the client runs on its defaults (connect 15 s, read 30 s). See "Timeout key notation" in `toolarium-quarkus-external-service-access`.
