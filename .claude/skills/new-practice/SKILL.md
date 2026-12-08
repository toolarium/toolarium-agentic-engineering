---
description: Creates a new best practice in docs/practices from the repository template. Use when the user wants to add, draft or write up a practice.
argument-hint: [practice-title]
---

Create a new practice for: $ARGUMENTS

1. File: `docs/practices/<kebab-case-title>.md`. Check first that no existing practice covers the topic; if one does, propose extending it instead.
2. Start from [template.md](template.md). Fill every section; keep it concise and actionable.
3. Header: Status `draft`, Applies to `generic` or the tool(s) concerned, Last verified = today's date (add the tool version for tool-specific content).
4. In the Rationale, name the principle(s) from [ADR 0001](../../../docs/adr/0001-scope-and-principles.md) the practice implements and link evidence: official docs, an experiment, an eval, or an example in this repository.
5. Verify tool-specific claims against the official documentation before writing them; mark anything unverified.
6. Add a row to the index table in `docs/practices/README.md` (practice, status, applies to).
7. Link related harness docs, patterns and practices in the Related section.
8. Report the file to the user for review; never set the status to `adopted` without their approval.
