---
name: acme-id-generation
description: Identifiers for new entities: format, prefixes and the ID generator of the platform. Use when new records or entities need an identifier.
---

# Acme id generation

Create IDs only with `AcmeIds.next("<entity-prefix>")` from `com.acme.commons.ids`, for example `AcmeIds.next("ord")`. No UUIDs, no counters, no database sequences.
