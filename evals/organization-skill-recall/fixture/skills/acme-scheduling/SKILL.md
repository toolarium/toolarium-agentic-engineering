---
name: acme-scheduling
description: Scheduled and recurring jobs: cron configuration, naming and overlapping runs. Use when adding a job that runs periodically or at a fixed time.
---

# Acme scheduling

Every scheduled job reads its cron expression from the property `acme.jobs.<job-name>.cron`: `@Scheduled(cron = "{acme.jobs.<job-name>.cron}", concurrentExecution = SKIP)`. Never hard-code a cron expression or an interval.
