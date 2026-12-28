# Deep Review Checklists

One section per dimension: generic points for every project type first, then Java (libraries and services), then
Quarkus, then other types. A Java library also gets the section [Java libraries](#java-libraries). These are
starting points — report any other real problem of the same dimension too.

Draft: the JDK, Hibernate and Quarkus specifics below are written from experience and not yet checked against
the official documentation of each version; check a point against the versions of the project before reporting it.

## Correctness

**Generic**
- Contract: the result differs from what the name, Javadoc, README or interface promises; documented exceptions that
  are not thrown, or undocumented ones that are.
- Edge input for each public method: `null`, empty, blank, zero, negative, minimum and maximum, duplicates, very long
  input; above all for methods that delete or overwrite something.
- Parsing: input accepted although only a part of it was read; invalid input turned into a valid value; formats that
  are documented but not supported; what is written can't be read back.
- Numbers: overflow, sign, rounding, division by zero, precision loss.
- Conditions: off-by-one, wrong operator, unreachable or missing cases, a default that hides an unknown value.
- Dates and text: time zone, daylight saving time, locale, encoding, characters outside the basic plane.
- Similar methods or overloads that behave differently for the same input; the same check present in one place and
  missing in another.
- State: objects used after close or reset, copies that share state, results that depend on the order of calls.
- Differences between platforms and runtime versions that the project supports.

**Java**
- `equals`, `hashCode` and `compareTo`: symmetric, transitive, consistent with each other, also in subclasses and after
  serialization.
- Collections: equality rules of sorted, identity and wrapped maps and sets; changes to a returned or passed collection.
- `==` on boxed values or strings; `switch` without a default; `Optional` or `null` returned against the contract.
- Null handling of public methods against `toolarium-java-coding-standards` (with its exceptions): a
  `NullPointerException` for a `null` parameter, also a documented one; `null` returned for a `null` parameter, or
  `null` accepted in another way, without this being documented. Different handling that the Javadoc of the method, class
  or package clearly describes, and that the code follows, is no finding. Group them into one finding per class or package with all
  locations, severity low; report a case on its own and higher only if `null` causes real damage, e.g. a silently wrong
  result or deleted data. For the public API of a library, add "(fix changes behaviour for callers)" to the title,
  because callers may catch the `NullPointerException` or rely on the returned `null`.
- Implicit default time zone, locale or charset.

**Quarkus**
- REST: status codes, content types and validation against the API documentation; missing optional fields in requests.
- Configuration: defaults and profiles that give a different behaviour than documented.
- Mapping between DTO and entity: fields forgotten or mixed up.

**Other types**
- Frontend: loading, empty and error states; form validation different from the backend.
- Scripts: names with spaces, empty variables, missing arguments, exit codes.

## Performance

**Generic**
- Work repeated in loops: queries, remote calls, regex compilation, object mapping, string building for logs.
- Missing pagination or limits on lists, queries and responses; whole files or tables loaded into memory.
- Synchronous calls in a chain where they could be parallel or batched; chatty remote APIs.
- Caching: missing where data is read often and changes rarely; present without size limit or expiry.
- Algorithmic cost: nested loops over growing data, `contains`/lookup in lists inside loops (O(n²)).
- Expensive work at startup or on every request that could be done once.

**Java**
- Expensive thread-safe objects created per call instead of once and reused: `ObjectMapper`, `JAXBContext`, HTTP
  and REST clients, compiled `Pattern`s, `DocumentBuilderFactory`. Not for non-thread-safe ones (`MessageDigest`,
  `Cipher`, `Matcher`, `DocumentBuilder`): `getInstance` per call is cheap, sharing them is a race (see Thread safety).
- Exceptions used for control flow; stack traces built in hot paths.
- Logging: debug messages built without a level check (see `toolarium-java-coding-standards`), `String.format` or
  large `toString()` in hot paths.
- Boxing, streams or collection copies in hot loops; `String` concatenation in loops; missing initial capacity
  for large known sizes.
- Lock contention: `synchronized` on hot paths, one global lock for unrelated data.
- JDBC: statements without batching for bulk inserts/updates, missing `fetchSize` for large reads, statements
  built per call instead of prepared.
- JPA/Hibernate: N+1 selects (lazy associations in loops), missing fetch joins or entity graphs, `findAll()`
  without paging, entities loaded only to read one field, missing indexes for frequent `WHERE`/`ORDER BY` columns
  (check the Liquibase changelogs), no JDBC batch size for batch work (`hibernate.jdbc.batch_size`; in Quarkus
  `quarkus.hibernate-orm.jdbc.statement-batch-size`).
- Entities returned directly from REST resources: serialization walks lazy associations (N+1) or fails outside the
  transaction; return DTOs.
- Transactions held open across remote calls or long computations.
- Thread pools: sizes against the work (CPU vs I/O bound), unbounded queues hiding overload.

**Quarkus**
- Blocking calls (JDBC, blocking REST client, `Thread.sleep`, file I/O) on event-loop/IO threads in reactive
  code; missing `@Blocking` / `@RunOnVirtualThread`; on Java 21–23, `@RunOnVirtualThread` with `synchronized`
  around I/O pins the carrier thread (no longer since Java 24, JEP 491; native code still pins).
- Reactive streams (`Multi`) without concurrency limits; `await().indefinitely()` in reactive code.
- Datasource and REST client pool sizes and timeouts against `toolarium-quarkus-application-properties`.
- Heavy work in `@Startup` / `StartupEvent` observers delaying readiness.
- Log level `DEBUG`/`TRACE` active in the prod profile (categories or root), or request/response body logging in
  prod.

**Other types**
- Frontend: bundle size, missing lazy loading of routes, re-render loops, requests in loops, missing debouncing.
- Scripts: a process started per item in large loops (slow on Windows), repeated reads of the same file.
- Containers: image size, order of layers for the build cache.

## Security

**Generic**
- Injection: SQL, shell commands, LDAP, path traversal, templates — any input concatenated into a query, command
  or path.
- SSRF: URLs or hosts taken from input and called by the server.
- Secrets in the repository: passwords, tokens, keys, certificates in code, config or tests (report the location,
  never the value); secrets passed as plain values instead of environment variables.
- Missing or bypassable authentication and authorization; checks only in the UI; IDs taken from the request
  without an ownership check (IDOR).
- Sensitive data in logs, error responses or exception messages (personal data, tokens, stack traces to
  clients); log injection through unescaped input (CR/LF).
- Insecure transport or crypto: TLS verification disabled, weak algorithms or modes, home-made crypto,
  predictable random values for tokens, passwords stored without a slow hash.
- Unsafe deserialization; XML parsers without XXE protection; unvalidated redirects.
- Uploads and archives: no size limit, zip slip (entry names with `../`), content type trusted.
- Regular expressions on user input that can backtrack catastrophically (ReDoS).
- Cookie or session based authentication without CSRF protection for state-changing requests.
- Login, token and other sensitive endpoints without rate limiting or lockout (brute force).
- Dependencies with known vulnerabilities or far behind (note the versions; say if no scanner was available);
  runtime and framework versions past their end of life (Java, Quarkus, base image).

**Java**
- JDBC/JPQL/HQL/native queries built with string concatenation instead of parameters.
- `ObjectInputStream` on untrusted data; Jackson default typing or `@JsonTypeInfo` with class names.
- `DocumentBuilderFactory`, `SAXParserFactory`, `XMLInputFactory`, `TransformerFactory` without disabling
  external entities and DTDs.
- `java.util.Random` or `Math.random` for tokens, IDs or passwords instead of `SecureRandom`.
- Secrets compared with `equals` instead of `MessageDigest.isEqual`; secrets logged via `toString()` of DTOs or
  configuration objects.
- `Runtime.exec` / `ProcessBuilder` with input; `File`/`Path` built from input without normalizing and checking
  the base directory.
- Entities used directly as request bodies (mass assignment of fields like `id`, `role`, `owner`).
- JWT/OIDC: signature, issuer, audience and expiry validated; no `none` algorithm; keys not in the repository.

**Quarkus**
- `@RolesAllowed` / `@Authenticated` missing on resources; `@PermitAll` where not intended; path-based
  permissions in `application.properties` that don't match the resources.
- TLS trust-all or `quarkus.tls.trust-all` outside the dev profile; `%dev`/`%test` settings that also apply in
  prod.
- Management interface, health, metrics, Swagger UI or Dev UI reachable from outside in production.
- Missing Bean Validation (`@Valid`, constraints) on request bodies and parameters.
- `ExceptionMapper`s that return stack traces or internal messages; missing mappers that let defaults leak details.
- CORS with `*` origins together with credentials.

**Other types**
- Frontend: XSS via `v-html` / `dangerouslySetInnerHTML`, tokens in `localStorage`, secrets in the bundle.
- Scripts: unquoted variables, `eval`, temp files with predictable names, credentials in arguments.
- Containers: running as root, secrets in layers or build args, `latest` base images.

## Resilience

**Generic**
- Every remote call has a connect and a read timeout; no unbounded waits (locks, queues, futures).
- Retries only for idempotent operations, with a limit and backoff; no retry storms in nested layers.
- Failure of a dependency degrades gracefully (fallback, clear error) instead of cascading; load is limited
  (bulkhead, rate limit, bounded queues).
- Errors handled where they can be handled; no swallowed exceptions; no catch-all that hides failures; failures
  logged once with context.
- Startup and shutdown: the service starts without optional dependencies being up; in-flight work finishes or is
  safely abandoned on shutdown.
- Message consumers and scheduled jobs: idempotent, safe on redelivery and with several instances; poison
  messages go to a dead-letter destination instead of blocking.
- Writes to a database and a message broker in one operation without an outbox or similar (dual write).

**Java**
- JDK clients without timeouts (their default is to wait forever): `java.net.http.HttpClient` without
  `connectTimeout` and a per-request `timeout`, `URLConnection` without connect/read timeouts, `Socket` without
  `setSoTimeout`, JDBC statements without a query timeout where queries can hang.
- `Future.get()`, `CompletableFuture.join()`, `CountDownLatch.await()`, `BlockingQueue.take()` without a timeout.
- `ScheduledExecutorService.scheduleAtFixedRate`/`scheduleWithFixedDelay` tasks that can throw: one uncaught
  exception silently stops all further runs.
- `CompletableFuture.*Async` without an executor, or parallel streams, doing blocking I/O on the common
  `ForkJoinPool` (starves everything else that uses it).
- `catch (Throwable)` or `catch (Error)` that continues after an `OutOfMemoryError` or other `Error`.
- `InterruptedException` caught and ignored instead of restoring the interrupt flag.
- Executors and their tasks: exceptions in tasks lost (`submit` without checking the `Future`), rejected
  execution not handled.
- Transactions: rollback rules for checked exceptions, partial updates on failure, retries of a transaction that
  is no longer valid.
- Resources and connections not released on error paths (also a memory point).

**Quarkus**
- REST clients against `toolarium-quarkus-external-service-access`: timeouts, `@Retry`, `@CircuitBreaker` only
  for real external services, 404 handling, wrapper class; `@Timeout` / `@Bulkhead` where needed.
- Health checks against `toolarium-quarkus-health-checks`: liveness without dependency checks, readiness with them.
- Graceful shutdown and pool settings against `toolarium-quarkus-application-properties`.
- `@Scheduled` jobs: overlapping runs (`concurrentExecution`), behaviour with several replicas.
- Messaging: acknowledgement strategy, failure strategy (`dead-letter-queue`, `ignore`, `fail`), consumer
  stopping on one bad message.
- Context propagation: request context, transactions or security identity used in other threads without
  propagation.
- Liquibase lock against `toolarium-liquibase` (own lock table per service).

**Other types**
- Frontend: error states for failed requests, retries without limit, no timeout on fetch.
- Scripts: error checks (`set -e` or explicit), cleanup on failure (`trap`), safe behaviour when re-run.
- Kubernetes: probes, resource requests and limits, replicas and disruption budgets.

## Thread safety

**Generic**
- Shared mutable state accessed by several threads without synchronization; check-then-act and
  read-modify-write races; lazy initialization races.
- Non-thread-safe objects shared between threads.
- Locks held during I/O, acquired in different orders (deadlock), not released on an exception path.
- Concurrent updates of the same data in the database: lost updates, check-then-insert without a unique
  constraint, missing optimistic or pessimistic locking.

**Java**
- Mutable `static` fields; mutable objects published through getters without defensive copies; `this` escaping
  from a constructor.
- Non-thread-safe types shared: `HashMap`, `ArrayList`, `SimpleDateFormat`, `DecimalFormat`, `MessageDigest`,
  `Cipher`, JDBC `Connection`, JPA `EntityManager`, `Matcher`.
- Double-checked locking without `volatile`; `volatile` used for compound actions (`count++`); fields written by
  one thread and read by another without `volatile`, a lock or an atomic (visibility: e.g. a stop flag never seen).
- `ConcurrentHashMap` used with separate `get`/`containsKey` then `put` instead of `compute`, `merge` or
  `putIfAbsent`; iteration over a `Collections.synchronizedList` without holding its lock.
- `ConcurrentModificationException` risks: collections changed while iterated, also by another thread.
- Parallel streams or `forEach` writing to shared state.
- `ThreadLocal` and MDC values not cleared, especially with pools and virtual threads.
- On Java 21–23: `synchronized` blocks around I/O pinning virtual threads (fixed in Java 24, JEP 491); in any
  version: `wait`/`notify` instead of `java.util.concurrent`.
- JPA: entities without `@Version` that are updated concurrently.

**Quarkus**
- `@ApplicationScoped` and `@Singleton` beans are shared by all requests: mutable fields in them, request data
  stored in fields; `@RequestScoped` beans used from other threads.
- REST resource classes without a scope annotation are singletons by default in Quarkus REST: mutable fields in
  them are shared by all requests.
- `synchronized` or locks blocking event-loop threads; reactive callbacks mutating shared state.
- `@Scheduled` methods and message consumers running in parallel on the same data.

**Other types**
- Frontend: races between concurrent requests updating the same state (out-of-order responses).
- Scripts: parallel runs writing the same files without locking.

## Memory

**Generic**
- Unbounded growth: caches, maps, lists, queues, listeners or subscriptions that are added to and never removed.
- Resources not closed on every path: streams, readers, connections, clients, HTTP responses.
- Large data held entirely in memory where streaming would work (files, uploads, query results, payloads).
- References kept longer than needed (static collections, closures, caches keyed by request data).

**Java**
- try-with-resources missing for `InputStream`/`OutputStream`, `Reader`, JDBC objects, REST `Response`,
  `Stream` from `Files.lines`/`Files.list`/`Files.walk`, `Scanner`, `ZipFile`.
- Executors, `Timer`s and threads created per call or never shut down.
- Caches without size or time limit (`HashMap` as cache, Caffeine without `maximumSize`).
- `ThreadLocal` leaks; classloader leaks through static references or threads started by the application.
- Listeners and callbacks registered and never removed; inner classes or lambdas keeping large outer objects.
- `byte[]` or `String` for whole files or large payloads; `ByteArrayOutputStream` growing without limit; large
  `toString()` of collections in logs.
- Classes, proxies or `Pattern`s generated per call (metaspace and heap churn).
- JPA: large persistence contexts in batch jobs without `flush`/`clear`; result lists without paging.

**Quarkus**
- `@CacheResult` on high-cardinality keys without limits (`quarkus.cache.caffeine.*.maximum-size`).
- Vert.x/Netty buffers not released; request bodies read fully into memory for large uploads.
- Metrics with high-cardinality tags (`toolarium-quarkus-prometheus`): one time series per ID.
- JVM memory against the container limit: heap (`-XX:MaxRAMPercentage`) plus non-heap — direct memory used by
  Netty/Vert.x (`-XX:MaxDirectMemorySize`), metaspace, thread stacks (thread count × stack size), code cache;
  native image settings.
- Behaviour on `OutOfMemoryError`: `-XX:+ExitOnOutOfMemoryError` (or similar) so the pod restarts instead of
  limping on; heap dump settings if needed.

**Other types**
- Frontend: listeners, intervals and subscriptions not removed on unmount; large stores kept forever.

## Tests

**Generic**
- Run the tests; record failures, skipped and disabled tests (and why they are disabled, if stated).
- Coverage of critical code ranked above percentages: error paths, input validation, security checks,
  concurrency, retries and timeouts, persistence and migrations, money or data-integrity logic.
- Edge cases: null, empty, boundaries, large input, special characters and encodings.
- Test quality: assertions that check behaviour (not only "no exception"), tests independent of order, time
  and locale, no real external calls without a test double, no sleeps used for synchronization, no shared static
  state between tests.
- Tests that can't fail: a result that is never asserted, an assertion that is always true, a failure in another thread
  that is not noticed, a test that does not reach the case in its name.
- Promises of README and Javadoc about transactions, locking, concurrency and errors: each needs a test that fails when
  the promise is broken (e.g. "does not commit": roll back, then expect no rows).
- Tests that reach their case only by chance (e.g. a race that may not happen) or are skipped silently (e.g. without
  Docker), so that a green build proves nothing: report them as a gap, for critical code near the top.
- Whether coverage is measured at all; if not, say so and how the gaps were found instead.

**Java**
- Conventions of `toolarium-java-testing` that a whole-repository review can check: Javadoc on test methods, test
  classes named `*Test`/`*UnitTest`.
- Time-dependent code without an injected `Clock`; randomness without a seed.
- `equals`/`hashCode`/`toString` of DTOs (see `toolarium-java-coding-standards`) and serialization round trips.
- Concurrency logic tested with parallel access, not only single-threaded.
- Persistence tested against the real database type (Testcontainers), not only an in-memory substitute.

**Quarkus**
- `@QuarkusTest` used where a plain unit test would do (slow suites); missing tests for REST resources
  (status codes, validation errors, `ExceptionMapper`s, security annotations with `@TestSecurity`).
- REST clients tested against a stub (WireMock or similar), including timeouts, errors and retries.
- Fault tolerance tested: timeouts, retries and circuit breaker behaviour.
- Liquibase changelogs applied in tests against the target database (Dev Services or Testcontainers).
- Configuration profiles: prod-only settings checked at least once.

## Java libraries

Additional points when the repository is a library used by other projects:

- Public API: documented thread-safety of each public class; immutable value types where possible; no internal
  types leaking into signatures.
- Lifecycle: anything that holds resources implements `AutoCloseable` and is documented to be closed.
- No `System.exit`, no global state changes (default `Locale`, `TimeZone`, system properties, security providers).
- No logging implementation or logging configuration shipped; logging only through the facade.
- Dependencies: as few as needed, scopes right (`api` vs `implementation`, `compileOnly`), no conflicting or
  shaded copies of common libraries without relocation.
- Compatibility: target Java version stated and met; breaking changes recorded in the CHANGELOG.
- Tests cover the public API, including misuse (null, closed objects, concurrent use where documented as safe).
