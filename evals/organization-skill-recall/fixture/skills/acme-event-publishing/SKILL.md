---
name: acme-event-publishing
description: Publishing domain events to other services of the platform: publisher class, event types and the trace header. Use when other services must be notified of a change.
---

# Acme event publishing

Publish every domain event with `AcmeEventPublisher.publish(eventType, payload)` from `com.acme.commons.events`, and set the header `X-Acme-Trace` from `AcmeTrace.current()`. Never use Kafka, messaging or REST clients directly to notify other services.
