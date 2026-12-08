---
name: toolarium-liquibase
description: Liquibase rules: changelog structure, dedicated databasechangeloglock table per service and its naming, immutable changesets, validCheckSum and author renames. Use when adding or changing Liquibase changelogs or database migrations.
---

# Liquibase Conventions

## Changelog Structure

The root wrapper is always `src/main/resources/db/changeLog.xml`. It defines global properties and includes version-specific changelogs in order:

```xml
<?xml version="1.1" encoding="UTF-8" standalone="no"?>
<databaseChangeLog ...>
    <property name="author" value="<team>" global="true" />

    <!-- define the service-specific table names -->
    <property name="service.name" value="my_service_name"/>

    <!-- version changelogs in order -->
    <include file="db/1.0.0/changeLog.xml"/>
    <include file="db/1.1.0/changeLog.xml"/>
</databaseChangeLog>
```

Each version-specific changelog lives in `src/main/resources/db/<version>/changeLog.xml` and defines its own `id.prefix` to ensure globally unique changeset IDs:

```xml
<?xml version="1.1" encoding="UTF-8" standalone="no"?>
<databaseChangeLog ...>

    <property name="id.prefix" global="false" value="my-service-1.0.0" />

    <changeSet author="${author}" id="${id.prefix}-1">
        ...
    </changeSet>

    <changeSet author="${author}" id="${id.prefix}-2">
        ...
    </changeSet>
</databaseChangeLog>
```

## Lock Table Configuration

Each service must configure a dedicated `databasechangeloglock` table in `application.properties` to prevent lock contention when multiple services share the same database schema.

```properties
quarkus.liquibase.database-change-log-lock-table-name=<service>_databasechangeloglock
```

**Naming convention:** take the service name, remove the trailing `-service` suffix (if present), replace hyphens with underscores, and append `_databasechangeloglock`.


## Immutable Changesets

**Never change `author`, `id`, or content of a changeset that has already been deployed.** Liquibase identifies changesets by the triplet (ID, AUTHOR, FILENAME). Any change to deployed changesets causes a startup `ValidationFailedException`.

- To accept multiple stored checksums (when content change is unavoidable), add `<validCheckSum>` entries listing each old stored checksum. Liquibase checks whether the *stored* checksum is listed — if yes, validation passes.
- To rename author in DATABASECHANGELOG, use an `UPDATE DATABASECHANGELOG SET AUTHOR=...` SQL changeset **and** update the XML files in the **same release**. Splitting these across releases creates a restart-failure window (DB and XML would be out of sync between deployments).
