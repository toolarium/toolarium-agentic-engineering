---
name: acme-audit-logging
description: Audit trail for compliance: recording who did what and when, and where it is kept. Use when actions must be recorded for compliance or audits.
---

# Acme audit logging

Record audit entries with `AcmeAudit.trail(actor, action, subjectId)` from `com.acme.commons.audit`; it writes to the audit store. Never use a normal logger or an own database table for audit entries.
