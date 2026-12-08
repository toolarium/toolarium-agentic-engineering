---
name: toolarium-quarkus-health-checks
description: Quarkus liveness and readiness probes with SmallRye Health: what belongs in which probe, how to implement them, typical mistakes. Use when adding or changing health checks in a Quarkus service.
---

# Health Checks (Liveness and Readiness)

Every Quarkus service must expose liveness and readiness probes via SmallRye Health. The two probes have different consequences and must never be mixed up — a readiness check in the wrong place takes the whole service offline, a liveness check in the wrong place causes restart storms.

## Dependency and Endpoints

Add the extension in the `// readiness and liveness probe support` section of `build.gradle` (section order per the canonical template must be preserved):

```gradle
// readiness and liveness probe support
implementation "io.quarkus:quarkus-smallrye-health"
```

The extension exposes:

| Endpoint | Probe |
|----------|-------|
| `/q/health/live` | Liveness |
| `/q/health/ready` | Readiness |
| `/q/health/started` | Startup |

## Probe Semantics

| Probe | Consequence of DOWN | Must answer |
|-------|---------------------|-------------|
| Readiness | Pod is removed from load balancing — receives no traffic | "Is something this instance needs unavailable, so it must not receive traffic right now?" |
| Liveness | Container is restarted | "Is something wrong that can only be fixed by a restart?" |

## Readiness Rules

Readiness goes DOWN only when an **essential** dependency is unavailable — one without which the instance cannot serve any meaningful request:

- The service's own database. The built-in datasource readiness check (`quarkus.datasource.health.enabled`, enabled by default) covers this — do not write a custom check for it.
- Startup work that has not completed yet (e.g. required configuration or tenant initialization).
- A downstream system the service is a pure facade for — every request fails without it. This must be a documented, conscious decision (comment on the check explaining why the dependency is essential).
- The shutdown of the instance. The built-in `ShutdownReadinessCheck` of the extension reports DOWN during the graceful shutdown delay (`%prod.quarkus.shutdown.delay-enabled`, see the Application Properties guideline) — do not write a custom check for it.

**Optional or degradable downstream services must never fail readiness.** Every external service call is already wrapped in `@Retry`/`@CircuitBreaker` (see the External Service Access guideline); an outage there is answered per request with a 503 or degraded response — not by refusing all traffic.

Readiness checks must be cheap and bounded: no expensive queries, and any remote check must respect the standard connect/read timeouts.

## Liveness Rules

Liveness reports DOWN only for states that a restart actually fixes. A liveness check must:

- **Never** call an external system — no database query, no HTTP call to another service.
- **Never** borrow a connection from a pool or wait on locks used by request processing.
- **Never** fail because of load-induced conditions such as an exhausted connection pool or blocked worker threads — after a restart the same load exhausts the pool again.

The default is a trivial always-UP liveness check. Only add logic when a specific, detectable, restart-fixable condition exists (e.g. a confirmed permanent deadlock), and document the justification with a comment on the check.

## Custom Check Examples

```java
/**
 * Readiness: DOWN while the essential tenant configuration has not been loaded yet.
 */
@Readiness
@ApplicationScoped
public class TenantConfigurationReadyCheck implements HealthCheck {

    private final TenantConfigurationHolder tenantConfigurationHolder;

    @Inject
    public TenantConfigurationReadyCheck(TenantConfigurationHolder tenantConfigurationHolder) {
        this.tenantConfigurationHolder = tenantConfigurationHolder;
    }

    @Override
    public HealthCheckResponse call() {
        return HealthCheckResponse.named("tenant-configuration")
            .status(tenantConfigurationHolder.isInitialized())
            .build();
    }
}
```

```java
/**
 * Liveness: trivial check — the process can respond, no external systems or pooled resources involved.
 */
@Liveness
@ApplicationScoped
public class ServiceLivenessCheck implements HealthCheck {

    @Override
    public HealthCheckResponse call() {
        return HealthCheckResponse.up("service");
    }
}
```

When reviewing health checks, flag as a critical error: any `@Liveness` check that touches an external system, a datasource, or a pooled resource; any `@Readiness` check on a downstream service that is wrapped in `@Retry`/`@CircuitBreaker` and not documented as essential.

## Why the distinction matters

**Readiness on a shared, non-essential downstream system** turns a partial degradation into a total outage: when that downstream goes down, every pod of the service reports not-ready at the same time, the load balancer drains all of them, and even the requests that never needed the downstream now fail.

**Liveness on pool exhaustion or blocked threads** turns high load into a restart storm: the restart kills all in-flight requests, the pod comes back into the same load, the pool exhausts again, and the service crash-loops exactly when it is needed most. A restart only helps when the process itself is irrecoverably broken — that is the only condition liveness may report.
