---
name: toolarium-quarkus-prometheus
description: Prometheus metrics in Quarkus with Micrometer — required dependencies, /q/metrics endpoint and management interface, built-in binders, custom metrics (MeterRegistry, @Counted, @Timed), naming, low-cardinality tags, percentiles and histograms, common tags, Kubernetes scraping (annotations, ServiceMonitor). Use when adding, changing or reviewing metrics of a Quarkus service.
---

# Prometheus Metrics in Quarkus

Every Quarkus service exports its metrics in Prometheus format via Micrometer.

Source: [Quarkus Micrometer guide](https://quarkus.io/guides/telemetry-micrometer), [Deploying to Kubernetes](https://quarkus.io/guides/deploying-to-kubernetes) (verified 2026-12-08).

## Dependencies

Mandatory for every Quarkus service (see `toolarium-quarkus-build`):

```groovy
    // metrics
    implementation "io.quarkus:quarkus-micrometer"
    implementation "io.quarkus:quarkus-micrometer-registry-prometheus"
```

## Endpoint

- Default: `/q/metrics` on the main HTTP port (path `metrics` relative to the non-application root `q`).
- With the management interface (`quarkus.management.enabled=true`, build time) the metrics move to the management
  port: `http://0.0.0.0:9000/q/metrics`.
- `quarkus.micrometer.export.prometheus.path` changes the path (relative, or absolute such as `/metrics`).

Changing the path or enabling the management interface changes what Prometheus has to scrape — adapt the scrape
configuration (annotations, ServiceMonitor) in the same change.

## Built-in metrics

Quarkus instruments HTTP server and client, JVM and system automatically (`quarkus.micrometer.binder-enabled-default`
is `true`). Keep them on; switch individual binders off only with a reason
(`quarkus.micrometer.binder.http-server.enabled`, `…http-client.enabled`, `quarkus.micrometer.binder.jvm`,
`quarkus.micrometer.binder.system`).

Datasource pool metrics are **off** unless `%prod.quarkus.datasource.metrics.enabled=true` is set — mandatory for a
service with a database (see `toolarium-quarkus-application-properties`).

## Cardinality

Every unique combination of tag values is its own time series. Unbounded values make Prometheus slow and expensive.

- **HTTP URIs**: map paths with variable parts to a template with
  `quarkus.micrometer.binder.http-server.match-patterns`, and exclude technical paths with
  `quarkus.micrometer.binder.http-server.ignore-patterns`.
- **Custom tags must have low cardinality**: never user ids, request ids, e-mail addresses, timestamps or free text
  as a tag value. Use a small, fixed set of values (status, type, outcome).
- **A meter name always has the same tag keys.** Since Quarkus 3.34, registering the same name with different tag
  keys throws at runtime in the Prometheus registry (see `toolarium-quarkus-migration`, step 3.20 → 3.40).

## Custom metrics

Inject the `MeterRegistry` and build meters with dot-separated, lowercase names:

```java
@ApplicationScoped
public class OrderMetrics {

    private final Counter ordersCreated;

    /**
     * Instantiates the order metrics.
     *
     * @param registry the meter registry
     */
    @Inject
    public OrderMetrics(MeterRegistry registry) {
        this.ordersCreated = Counter.builder("orders.created")
            .description("Number of created orders")
            .tag("channel", "web")
            .register(registry);
    }

    /**
     * Counts a created order.
     */
    public void orderCreated() {
        ordersCreated.increment();
    }
}
```

For simple cases, annotate methods with `@Counted` or `@Timed`; `@MeterTag` on a parameter adds a tag value from the
argument — only for low-cardinality arguments.

Names: dots separate the segments; Micrometer converts them for Prometheus (`http.server.requests` →
`http_server_requests_seconds`, the unit suffix comes from the timer's time unit; counters get `_total`). Set units
with `baseUnit(...)` (`BaseUnits`), don't put units into the name yourself.

## Percentiles and histograms

Configure distribution statistics with a `MeterFilter` bean for the meters that need them:

```java
@Produces
@Singleton
public MeterFilter orderTimerDistribution() {
    return new MeterFilter() {
        @Override
        public DistributionStatisticConfig configure(Meter.Id id, DistributionStatisticConfig config) {
            if (id.getName().startsWith("orders.processing")) {
                return DistributionStatisticConfig.builder()
                    .percentilesHistogram(true)
                    .build()
                    .merge(config);
            }
            return config;
        }
    };
}
```

Prefer **histogram buckets** (`percentilesHistogram`) over client-side **percentiles**: percentiles are computed per
instance and cannot be aggregated across pods; buckets can (`histogram_quantile` in PromQL). Enable them only for the
meters that need them — every bucket is a time series.

## Common tags

Tags that every meter should carry (e.g. the application) are added once with `MeterFilter.commonTags(...)` in a
`@Produces @Singleton` method, not on each meter. `@MeterFilterConstraint(applyTo = PrometheusMeterRegistry.class)`
restricts a filter to the Prometheus registry.

## Kubernetes scraping

When the `quarkus-kubernetes` extension generates the manifests:

- `quarkus.kubernetes.prometheus.annotations` (default `true`) emits the `prometheus.io/*` scrape annotations.
- `quarkus.kubernetes.prometheus.generate-service-monitor` (default `true`) generates a `ServiceMonitor` for
  Prometheus Operator setups.

When the service maintains its own manifests, add the scrape annotations or a `ServiceMonitor` there, pointing to the
port and path of the metrics endpoint.

## Quarkus 4

`io.micrometer.prometheus.PrometheusMeterRegistry` moved to `io.micrometer.prometheusmetrics`, the simpleclient
(`io.prometheus.client.*`) is gone, and some metric names changed — adapt dashboards and alerts (see
`toolarium-quarkus-migration`, step 3.40 → 4.0).

## Review guidance

Flag as a violation:

- a missing `quarkus-micrometer` / `quarkus-micrometer-registry-prometheus` dependency
- a database service without `%prod.quarkus.datasource.metrics.enabled=true`
- a high-cardinality tag value (ids, free text) or an HTTP path with variable parts without a `match-patterns` entry
- one meter name registered with different tag keys
- a unit written into the meter name instead of `baseUnit(...)`
- a changed metrics path or management interface without the matching scrape configuration
