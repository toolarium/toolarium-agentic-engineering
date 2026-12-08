---
name: toolarium-quarkus-external-service-access
description: Calling other services from Quarkus — internal services of the same Kubernetes application (timeouts and @Retry, no circuit breaker) versus real external services (timeouts, @Retry and @CircuitBreaker); REST client URL and timeout properties (and which timeout notations Quarkus ignores), service wrapper class, defaults, 404 handling. Use when adding or reviewing a REST client in a Quarkus service.
---

# Service Access: Internal and External

Every call to another service from a Quarkus service follows a two-part pattern:

1. **Application properties** — URL and timeout settings per REST client, overridable via environment variables
2. **Service wrapper class** — an `@ApplicationScoped` bean that wraps the REST client and applies fault tolerance

The fault tolerance depends on **where the called service runs**:

| | Internal service | External service |
|---|---|---|
| What it is | Another service of the **same application**, deployed in the same Kubernetes application and called by its cluster-internal address | Everything else: third-party and SaaS APIs, services of other applications or teams, services in other clusters or networks |
| Connect and read timeout | yes | yes |
| `@Retry` | yes | yes |
| `@CircuitBreaker` | **no** | yes |

Decide per REST client and state the decision in the Javadoc of the wrapper class (`Internal service: …` / `External service: …`). If it is unclear whether a service is internal or external, ask — don't guess.

When reviewing, flag a `@CircuitBreaker` on a wrapper of an internal service and a missing `@CircuitBreaker` on a wrapper of an external service as a violation.

## Application Properties

For every REST client, define the URL, connect timeout, and read timeout in `application.properties`, in the Quarkus notation `quarkus.rest-client."<configKey>".<name>`. All three must be overridable via environment variables:

```properties
%prod.quarkus.rest-client."my-service".url=${MY_SERVICE_URL}
%prod.quarkus.rest-client."my-service".connect-timeout=${MY_SERVICE_CONNECT_TIMEOUT:5000}
%prod.quarkus.rest-client."my-service".read-timeout=${MY_SERVICE_READ_TIMEOUT:10000}
```

`my-service` is the `configKey` of `@RegisterRestClient(configKey = "my-service")`. Quote it: a key with a dot or a slash is otherwise not mapped.

Standard defaults:
- `connect-timeout`: `5000` ms
- `read-timeout`: `10000` ms baseline; use `15000` ms for services with known slower response times

Dev profile entries must also be present (URL only — timeouts use the default):
```properties
%dev.quarkus.rest-client."my-service".url=http://localhost:8006/api/my-service
```

### Timeout key notation

Only the following timeout keys take effect:

| Key | Effect |
|-----|--------|
| `quarkus.rest-client."my-service".connect-timeout` / `read-timeout` | applied — use this |
| `my-service/mp-rest/connectTimeout` / `readTimeout` | applied, legacy MicroProfile notation |
| `my-service/mp-rest/connect-timeout` / `read-timeout` | **ignored** |
| `quarkus.rest-client."my-service".connectTimeout` / `readTimeout` | **ignored** |

The legacy `<configKey>/mp-rest/<name>` notation only knows the MicroProfile spec names, which are camelCase. A kebab-case timeout there, or a camelCase one in the Quarkus notation, is ignored: Quarkus only logs an `Unrecognized configuration key` warning at startup, and the client silently runs on the defaults (connect 15 s, read 30 s). Values are in milliseconds in both notations.

When reviewing, flag both ignored forms as a configuration error.

## Service Wrapper Class

Every REST client interface must be wrapped in an `@ApplicationScoped` service class. The fault tolerance annotations are placed at the **class level** so that they apply uniformly to all methods.

**Internal service** — `@Retry` only:

```java
/**
 * Internal service: wraps the order service of the same application.
 */
@ApplicationScoped
@Retry(maxRetries = 2, delay = 500, retryOn = {jakarta.ws.rs.WebApplicationException.class, java.io.IOException.class}, abortOn = NotFoundException.class)
public class OrderService {
    // same structure as the external example below
}
```

**External service** — `@Retry` and `@CircuitBreaker`:

```java
/**
 * External service: wraps the API of the payment provider.
 */
@ApplicationScoped
@Retry(maxRetries = 2, delay = 500, retryOn = {jakarta.ws.rs.WebApplicationException.class, java.io.IOException.class}, abortOn = NotFoundException.class)
@CircuitBreaker(requestVolumeThreshold = 10, failureRatio = 0.5, delay = 10000, successThreshold = 2, skipOn = NotFoundException.class)
public class MyExternalService {

    private static final Logger LOG = LoggerFactory.getLogger(MyExternalService.class);

    private final MyServiceClient myServiceClient;

    /**
     * Instantiates a new MyExternalService.
     *
     * @param myServiceClient the REST client
     */
    @Inject
    public MyExternalService(@RestClient MyServiceClient myServiceClient) {
        this.myServiceClient = myServiceClient;
    }

    /**
     * Fetches a resource by id.
     *
     * @param id the resource id
     * @return the resource
     */
    public MyResource getById(String id) {
        try {
            return myServiceClient.getById(id);
        } catch (Exception e) {
            String message = String.format("Failed to get resource [%s]. Reason: %s", id, e.getMessage());
            LOG.warn(message);
            throw MyServiceException.unavailable(message);
        }
    }
}
```

## Default Annotation Values

Use these defaults unless there is a specific justified reason to deviate. Document any deviation with a comment.

```java
// internal and external
@Retry(maxRetries = 2, delay = 500, retryOn = {jakarta.ws.rs.WebApplicationException.class, java.io.IOException.class}, abortOn = NotFoundException.class)
// external only
@CircuitBreaker(requestVolumeThreshold = 10, failureRatio = 0.5, delay = 10000, successThreshold = 2, skipOn = NotFoundException.class)
```

### `@Retry`

| Parameter | Default | Meaning |
|-----------|---------|---------|
| `maxRetries` | `2` | Retry up to 2 times after the initial attempt |
| `delay` | `500` | Wait 500 ms between retries |
| `retryOn` | `WebApplicationException.class, IOException.class` | Retry on transient HTTP and I/O failures |
| `abortOn` | `NotFoundException.class` | Never retry on 404 — it is a valid domain response, not a transient error |

### `@CircuitBreaker` (external services only)

| Parameter | Default | Meaning |
|-----------|---------|---------|
| `requestVolumeThreshold` | `10` | Evaluate the failure ratio only after at least 10 requests in the rolling window |
| `failureRatio` | `0.5` | Open the circuit when 50% or more of requests fail |
| `delay` | `10000` | Keep the circuit open for 10 seconds before allowing a probe request |
| `successThreshold` | `2` | Require 2 consecutive successes to fully close the circuit again |
| `skipOn` | `NotFoundException.class` | Do not count 404 as a failure — it is a valid application response |

## Why `NotFoundException` is excluded

`NotFoundException` (HTTP 404) signals that the requested resource does not exist — it is a valid domain outcome, not a transient infrastructure failure. Retrying it wastes resources and adds latency. Counting it as a circuit-breaker failure would open the circuit under normal business conditions. Always exclude it via `abortOn` in `@Retry` and, for external services, `skipOn` in `@CircuitBreaker`.
