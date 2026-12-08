# CLAUDE.md

<!-- Template: keep it under 200 lines, only what Claude can't derive and needs in every session.
     See docs/practices/keep-instruction-file-lean.md. Delete these comments. -->

## Purpose

<One or two sentences: what this project is and who uses it.>

## Commands

- Build: `<build command>`
- All tests: `<test command>` · One test: `<single test command>`
- Lint one file: `<lint command> <file>`

## Structure

<Only what is not obvious from the tree, e.g. "API handlers in src/api/".>

## Conventions

- <Convention that differs from the language/framework default.>
- Details: [docs/<topic>.md](docs/<topic>.md)

## Boundaries

- Claude never commits or pushes (denied in settings); it proposes a commit message, the user commits.
- Tests run automatically before Claude finishes (Stop hook); lint runs on every edited file.
