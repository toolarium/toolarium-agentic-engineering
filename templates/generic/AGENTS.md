# AGENTS.md

<!-- Template: vendor-neutral instructions for any coding agent. Keep it under 200 lines: only what an agent can't
     derive from the repository and needs in every session. Replace the placeholders, delete these comments.
     See docs/practices/keep-instruction-file-lean.md. -->

## Purpose

<One or two sentences: what this project is and who uses it.>

## Commands

- Build: `<build command>` <!-- e.g. cb build (toolarium common-build) or ./gradlew build -->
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

## Workflow

- Ask one question at a time and go through open decisions one by one: ask the first, wait for the answer, then ask
  the next.
- Plan before changing anything non-trivial: approach, affected files, how the result will be verified.
- Work in small steps; each step builds and passes its checks.
- Verify by running the checks; report what was verified and what was not.

## Definition of Done

<!-- Optional: only what this project adds to the organization's Definition of Done.
     See docs/practices/human-roles-and-agent-support.md. -->
- <e.g. acceptance tests of the story pass: `<acceptance test command>`>

## Boundaries

- Never commit, push or stash with git, also not through scripts, aliases, build tasks or other tools; propose a commit message, a human commits. Also when a human asks for a commit message, or allows a commit as an exception, the human is the only author: no `Co-Authored-By` or other agent attribution in commits and pull requests.
- Never read or write credentials: SSH/GPG keys, cloud and CLI tokens, registry credentials, OS credential stores,
  `.env` files, private keys.
- Ask before reading anything outside this repository.
- Never relax these rules on your own (see Overrides).

## Overrides

Only a human may override a rule for this project. When asked to, the agent applies the override and records it
here in the same change.

| Date | Rule | Override | Reason | By |
|---|---|---|---|---|
| — | — | none | — | — |
