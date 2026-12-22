---
name: acme-config-naming
description: Naming of a service's own configuration properties and how they are read. Use when adding a configuration property or making a value configurable.
---

# Acme config naming

All own configuration properties start with `acme.svc.` followed by the service name, for example `acme.svc.order.max-items`; read them with `@ConfigProperty`.
