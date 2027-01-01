---
name: toolarium-changelog
description: Writing CHANGELOG.md entries from the product view (what was added, changed, deprecated, removed or fixed, and whether configuration is affected; no implementation details) in the exact format the toolarium-changelog-parser validates in every common-gradle-build. Use when writing, updating or reviewing a CHANGELOG.md.
---

# Changelog

## Content: the product view

A changelog entry is written for the people who use or operate the release, not for the developers who wrote it. It answers three questions: what can I do now, what behaves differently, and what do I have to change.

- **One entry per change a user can notice**: a feature, a changed behaviour, a fixed symptom. Do not write one entry per commit, file or class.
- **Configuration is always named.** For a new setting, give its name and default. For a changed default, give the old and the new value. For a renamed or removed setting, give the old and the new name. The same applies to environment variables, command line options, APIs, file formats and ports.
- **Required action is stated**: when users must do something (rename a property, migrate data, raise a version), the entry says so.
- **No implementation details**: no class, method or logger names, no refactorings, tests or internal build changes, no root cause, no explanation of how the fix works. That reasoning belongs in the code comment, the README or the commit message.
- **Changes users cannot see get no entry** (refactoring, tests, internal clean-up).
- **One short line** per entry where possible; wrap only when the configuration detail needs it.

| Section | Use for |
|---|---|
| `Added` | A new feature, setting, command or option |
| `Changed` | Changed behaviour or default, renamed setting |
| `Deprecated` | Still works but will be removed; name the replacement |
| `Removed` | A feature or setting that is gone; name the replacement |
| `Fixed` | A bug fix, described as the symptom the user saw |
| `Security` | A fixed vulnerability, also a dependency update for a CVE |
| `Performance` | A noticeable improvement in speed or resource use |

```markdown
# Correct
- Reports can be exported as CSV, set with `report.format` (default `pdf`).
- The default read timeout is now 30 seconds (was 60), set with `DATABASE_JDBC_READ_TIMEOUT`.
- `report.type` is renamed to `report.format`; the old name is no longer read.
- Login failed for passwords with umlauts.
- Updated the XML parser (CVE-2024-12345).

# Incorrect: implementation details, no user view
- Refactored ReportService and added a CsvWriter class.
- Fixed NullPointerException in LoginController.checkPassword because the charset was not set.
```

## Format: toolarium-changelog-parser

The content rules above apply to every changelog. The format rules below are only checked when the project is built with common-gradle-build: it validates `CHANGELOG.md` with the [toolarium-changelog-parser](https://github.com/toolarium/toolarium-changelog-parser) on every build (`validateChangelogFile`, default `true`); a snapshot build only warns, a release build fails. In other projects, follow them as the recommended format. Every rule below comes from the parser with the settings of common-gradle-build (its `changelog*` properties).

```markdown
# my-project

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.2.0] - 2026-12-19
### Added
- Reports can be exported as CSV, set with `report.format` (default `pdf`).
### Fixed
- Login failed for passwords with umlauts.

## [1.1.0] - 2026-11-01
### Changed
- The default read timeout is now 30 seconds (was 60).
```

### File

- **Header**: the first line is `# <project name>`, exactly the root project name. The text below it is the default `changelogDescription` of common-gradle-build, which the build writes; do not change it, not even a character.
- **Order**: newest version first.
- **Never `## [Unreleased]`**, although the parser accepts it: every entry belongs to a version, the one in the `VERSION` file of the current branch. Read `VERSION` before you write an entry; both files always go together.
- **Current version**: the newest released entry is the version of the `VERSION` file (`major.minor.revision`). No entry may be newer, and each version appears once. Add your entries to the entry of the current version; create it with today's date if it is missing.
- **Headings**: only `##` for a version and `###` for a section. No other heading levels (no `####`), no code blocks (a line starting with `#` inside one breaks the parsing), no link reference definitions (`[1.2.0]: https://…`) at the end of the file.

### Version heading

- Format: `## [1.2.0] - 2026-12-19`. The brackets, and spaces inside them (`[ 1.2.0 ]`), are allowed.
- **Version numbers only**: no `v` prefix (`[v1.2.0]` fails) and no `-SNAPSHOT`.
- The date is ISO `YYYY-MM-DD` without parentheses; it may be left out. Use `-` as the separator. `[YANKED]` may follow the date.
- An optional description directly below the heading ends with `.` or `!`.

### Sections

- Only the seven names above, spelled exactly (`### Added`, not `### added` or `### New`).
- Each section at most once per version, never empty. A released version has at least one section.

### Entries

- Each entry starts with `- ` (or `* `) in the first column. **No nested or indented bullets**, and **no blank line** between the entries of a section.
- A long entry continues on the next line (indenting it is allowed), without a blank line.
- It **ends with `.` or `!`**, also after code or a parenthesis: `` … (default `pdf`). ``
- It has **at least two words**.
- **No URLs** (`http://`, `https://`, `ftp://`).
- **Ticket and CVE IDs** go into one list in parentheses at the end of the entry: `Updated the XML parser (CVE-2024-12345, ABC-1234).` The parser reads the last parenthesis of an entry as such a list and does not check what is inside.
- **Identifiers in the text**, such as `SHA-256`, `ISO-8859-1` or `localhost:8080`, are allowed: common-gradle-build turns the identifier check off by default (`changelogIdCommentCheckExpression`, default `none`, since v1.7.0). A project that sets a regular expression there, and common-gradle-build before v1.7.0 (which use the parser default), reject matching text in an entry: up to three letters, digits or `_`, then `-`, `_` or `:`, then three or more digits. Then rephrase it (`SHA256`, `ISO 8859-1`, `port 8080`).

## Check

Build the project with `cb`: the build reports every violation. Without a build, validate the file structure with the parser's command line tool (which `java`: see `toolarium-common-build`, "Java and other tools"). It does not check the project name, the header text and the current version, and it uses the parser defaults: it also reports identifiers such as `SHA-256` that the build allows.

```bash
java -jar toolarium-changelog-parser-<version>-runner.jar --validate CHANGELOG.md
```

When reviewing a changelog, flag every entry that describes the implementation instead of the change for the user, a changed setting without its name or default, and every violation of the format rules above.
