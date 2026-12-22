---
name: acme-feature-flags
description: Feature toggles: switching functionality on and off at runtime and naming the flags. Use when a feature must be switchable without a deployment.
---

# Acme feature flags

Check toggles with `AcmeFlags.isOn("ff-<name>")` from `com.acme.commons.flags`; flag names start with `ff-`. No configuration properties or environment variables for toggles.
