---
name: toolarium-java-coding-standards
description: Java coding standards of toolarium projects (checkstyle of common-gradle-build): debug-log guards, no throwable on warn/error, private attributes, declaration order, Javadoc, DTO equals/hashCode/toString, no ternary operators, no duplicate string literals. Use when writing, changing or reviewing Java code.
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
 * @see ICache#get(Object)
 */
@Override
public V get(K key) {
    // ...
}
```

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
