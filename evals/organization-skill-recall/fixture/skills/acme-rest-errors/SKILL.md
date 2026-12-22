---
name: acme-rest-errors
description: Error responses of REST endpoints: the problem format, status codes and Acme error codes. Use when an endpoint returns an error or handles a not-found case.
---

# Acme rest errors

Return errors as `AcmeProblem.of(status, code, message)` from `com.acme.commons.rest`. Error codes have the form `ACME-E` followed by four digits, for example `ACME-E0404` for "not found". Never return plain strings, `null`, an empty body or the default error body.
