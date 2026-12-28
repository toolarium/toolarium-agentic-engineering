---
name: toolarium-java-coding-standards
description: Java coding standards of toolarium projects (checkstyle of common-gradle-build): debug-log guards, no throwable on warn/error, private attributes, declaration order, Javadoc, null handling of public methods, DTO equals/hashCode/toString, no ternary operators, no duplicate string literals. Use when writing, changing or reviewing Java code.
---

# Java Coding Standards

## Logging

Every `LOG.debug()` call must be wrapped in an `if (LOG.isDebugEnabled())` check:
```java
// Correct
if (LOG.isDebugEnabled()) {
    LOG.debug("Processing request for path: {}", path);
}

// Incorrect - never do this
LOG.debug("Processing request for path: {}", path);
```

Never pass a throwable (stacktrace) to `LOG.warn()` or `LOG.error()`. Instead, log the full stacktrace at debug level first (inside an `isDebugEnabled()` guard), then log the message without the throwable at warn/error level:
```java
// Correct - debug with stacktrace first, then warn/error without
if (LOG.isDebugEnabled()) {
    LOG.debug("Consumer failed: " + e.getMessage(), e);
}
LOG.warn("Consumer failed: " + e.getMessage());

// Incorrect - never pass the throwable to warn or error
LOG.warn("Consumer failed: " + e.getMessage(), e);
LOG.error("Fatal error processing record: " + e.getMessage(), e);
```

## Class Attributes

All class attributes must be `private`. Use getters/setters for access.

## Declaration Order

Public static definitions must appear first in a class before private attributes:
```java
// Correct order
public class MyService {
    /** Default timeout in milliseconds. */
    public static final int DEFAULT_TIMEOUT = 30000;

    private static final Logger LOG = LoggerFactory.getLogger(MyService.class);
    private static final String CONFIG_FILE = "config.yml";

    private final Map<String, Object> cache = new ConcurrentHashMap<>();
    private String name;
}

// Incorrect - public constant after private
public class MyService {
    private static final Logger LOG = LoggerFactory.getLogger(MyService.class);
    public static final int DEFAULT_TIMEOUT = 30000;  // Wrong position!
}
```

## Javadoc

Every class, every public/protected method, and every public static attribute must have proper Javadoc. Proper means:
- A meaningful description (not just restating the method name)
- All parameters documented with `@param`
- Return value documented with `@return` (if not void)
- Exceptions documented with `@throws` (if applicable)

```java
/**
 * Service for performing JWT claim-based authorization.
 * Supports regex-based claim matching with OR logic.
 */
@ApplicationScoped
public class AuthorizationService {

    /**
     * Checks if the user is authorized based on the authorization configuration.
     *
     * @param identity the security identity containing JWT claims
     * @param config the authorization configuration
     * @return true if authorized, false otherwise
     * @throws IllegalArgumentException if the identity or the configuration is null
     */
    public boolean isAuthorized(SecurityIdentity identity, AuthorizationConfig config) {
        // ...
    }
}
```

When overriding a method or when the method is referenced by an API, `@see` alone is sufficient. Only add additional Javadoc if the implementation has behaviour worth documenting beyond what the parent defines:
```java
/**
 * @see ICache#get(Object)
 */
@Override
public V get(K key) {
    // ...
}

// Only add more if there is something extra to say
/**
 * Returns the cache entry for the given key. Returns null if the entry
 * has expired, even if still physically present in the store.
 *
 * @param key the cache key, must not be null
 * @return the cached value, or null if not present or expired
 * @throws IllegalArgumentException if the key is null
 * @see ICache#get(Object)
 */
@Override
public V get(K key) {
    // ...
}
```

## Null Handling

- A public method rejects an invalid `null` parameter with an `IllegalArgumentException` and a clear message (e.g. `Invalid date: null`), and documents it with `@throws`.
- Never let a public method throw a `NullPointerException`. Documenting it in the Javadoc is not a solution. This also excludes `Objects.requireNonNull` for parameters of public methods.
- Do not return `null` for an invalid `null` parameter. Returning `null` for another documented reason, e.g. "not found", is allowed.
- `null` is only allowed if the Javadoc defines its meaning, e.g. `null` for the default separator or to start now.
- Different handling is fine if it is clearly documented: the Javadoc of the method, class or package says what happens for `null`, e.g. "returns null if the text is null" or "returns false for null". Such a `null` is a valid input, not an invalid one. Only a `NullPointerException` stays wrong, even if documented.

```java
/**
 * Formats the date.
 *
 * @param date the date to format
 * @param separator the separator, or null for the default separator
 * @return the formatted date
 * @throws IllegalArgumentException if the date is null
 */
public String format(LocalDate date, String separator) {
    if (date == null) {
        throw new IllegalArgumentException("Invalid date: null");
    }

    String dateSeparator = separator;
    if (dateSeparator == null) {
        dateSeparator = DEFAULT_SEPARATOR;
    }
    // ...
}
```

Exceptions:
- **Inherited contracts take precedence**: if the overridden method or interface defines the behaviour for `null`, keep it, e.g. `equals(null)` returns `false` and `compareTo(null)` throws a `NullPointerException`.
- **REST endpoints** validate request values with Bean Validation, so that a missing value results in status 400: `@NotNull` for a required value, `@NotNull @Valid` for a required request body (`@Valid` alone accepts `null`). An unhandled `IllegalArgumentException` would normally result in status 500.

## DTO and Data Holder Classes

Classes that are DTOs or data holders (e.g., `ClaimRequirement`, `AuthorizationConfig`, `RouteDefinition`) must implement:
- `equals(Object)` method
- `hashCode()` method
- `toString()` method

## Checkstyle Rules

- **No ternary operators (question mark operator)** - use if/else instead:
  ```java
  // Incorrect - ternary operator not allowed
  String value = condition ? "yes" : "no";

  // Correct - use if/else
  String value;
  if (condition) {
      value = "yes";
  } else {
      value = "no";
  }
  ```
- No multiple string literals - extract to constants
- All test methods need Javadoc comments
