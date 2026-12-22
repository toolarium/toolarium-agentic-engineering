---
name: acme-outbound-http
description: Calling other services over HTTP: REST client configuration key, naming and timeouts. Use when the service calls another service synchronously.
---

# Acme outbound http

REST clients use the configuration key `acme-client-<target-service>`, for example `@RegisterRestClient(configKey = "acme-client-customer")`, and configure URL and timeouts under `quarkus.rest-client.acme-client-<target-service>.*`.
