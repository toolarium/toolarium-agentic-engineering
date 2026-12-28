# CLAUDE.md

<!-- Template: keep it under 200 lines, only what Claude can't derive and needs in every session.
     See docs/practices/keep-instruction-file-lean.md. Delete these comments. -->

## Purpose

<One or two sentences: what this project is and who uses it.>

## Commands

- Build: `<build command>`
- Compile check (fast, skips tests and reports): `<compile command>`
  <!-- e.g. cb -x test -x javadoc -x htmlDependencyReport -x checkstyleMain -x checkstyleTest
       with src/integration/java also: -x integration -x checkstyleIntegration -->
- All tests: `<test command>` · One test: `<single test command>`
- Lint one file: `<lint command> <file>`

## Structure

<Only what is not obvious from the tree, e.g. "API handlers in src/api/".>

## Conventions

- <Convention that differs from the language/framework default.>
- Details: [docs/<topic>.md](docs/<topic>.md)

## Boundaries

- Claude never commits, pushes or stashes with git (denied in settings and by a hook); it proposes a commit message, the user commits. Also when the user asks for a commit message, or allows a commit as an exception, the user is the only author: no `Co-Authored-By` or other Claude attribution (`attribution` in settings).
- Tests run automatically before Claude finishes (Stop hook); lint runs on every edited file.

## Overrides

Only a human may override a rule for this project. Claude never relaxes a rule on its own; when asked to, it
applies the override and records it here in the same change. Rules from user or managed settings can't be lifted
by project settings.

| Date | Rule | Override | Reason | By |
|---|---|---|---|---|
| — | — | none | — | — |
