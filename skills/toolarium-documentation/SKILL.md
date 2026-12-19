---
name: toolarium-documentation
description: Documentation rules: when README and CHANGELOG must be updated (how CHANGELOG entries are written: toolarium-changelog), docs/ and PlantUML diagrams. Use after a code change, or when writing README or docs.
---

# Documentation

## Documentation Requirements

**Every source code change must verify if README.md and CHANGELOG.md need to be updated accordingly.** When adding or modifying features, configuration options, or API behavior, ensure the documentation reflects these changes.

## CHANGELOG Entries

How CHANGELOG entries are written (product view, configuration, no implementation details) and the format the build validates are described in `toolarium-changelog`.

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
