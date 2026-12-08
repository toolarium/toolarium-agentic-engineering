---
name: toolarium-documentation
description: Documentation rules: when README and CHANGELOG must be updated, how CHANGELOG entries are written (one line, reader view, no implementation details), docs/ and PlantUML diagrams. Use after a code change, or when writing README, CHANGELOG or docs.
---

# Documentation

## Documentation Requirements

**Every source code change must verify if README.md and CHANGELOG.md need to be updated accordingly.** When adding or modifying features, configuration options, or API behavior, ensure the documentation reflects these changes.

## CHANGELOG Entries

A CHANGELOG entry gives the overview: the new feature or the changed behaviour, as a reader of the release sees it. It does **not** describe the implementation.

- One short line per entry.
- Name the setting and its default when a configuration option is added or changed, e.g. `` `DATABASE_JDBC_ORACLE_READ_TIMEOUT` (30000) ``.
- Leave out the mechanism, the root cause and the justification: no class, method or logger names, no explanation of why the old behaviour was wrong or how the fix works.
- That reasoning belongs in the code comment, the README or the commit message.

```markdown
# Correct
- A duplicate event type name is logged at WARN instead of ERROR, it is still answered with 409.
- Oracle driver Diagnose First Failure switched off (`DATABASE_JDBC_ORACLE_DIAGNOSE_FIRST_FAILURE`).

# Incorrect - implementation details
- A duplicate event type name is logged at WARN instead of ERROR: Hibernate's SqlExceptionHelper logs
  every SQLException before the code sees it, so the category is switched off in application.properties.
```

## Project Documentation Structure

Additional project documentation is placed in the `docs/` folder:

```
docs/
  diagrams/        ← visual diagrams (e.g., PlantUML)
  ...              ← other documentation files
```

## Diagrams

Diagrams are stored in `docs/diagrams/`. PlantUML diagram files use the `.plantuml` extension:

```
docs/diagrams/
  architecture.plantuml
  sequence-login.plantuml
```
