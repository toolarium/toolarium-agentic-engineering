# 0001 – Scope and principles

- **Status:** proposed
- **Date:** 2026-12-08

## Context

"Agentic engineering" is a young and fast-moving field. Without a clear scope, this repository risks becoming
an unfocused collection of prompts and tool tips that age quickly. Without shared principles, individual
practices may contradict each other and cannot be judged consistently.

## Decision

### Scope

**In scope** — everything that determines how software is developed with AI agents:

- Harness design and configuration (loop, tools, MCP, permissions, hooks, memory, sandboxing)
- Context engineering (instruction files, memory, retrieval, context budgeting)
- Development workflows and patterns (planning, implementation, verification, review)
- Multi-agent orchestration (subagents, delegation, parallel work)
- Safety and guardrails (least privilege, reversibility, secrets, supply chain)
- Automation and integration (CI/CD, scheduled/background agents, issue-to-PR flows)
- Evaluation (measuring whether agents and practices deliver the intended outcome)
- Team practices (ownership, review responsibility, collaboration between humans and agents)

**Out of scope:**

- Building LLM-powered end-user products in general (chatbots, RAG applications) — unless the topic concerns
  the development process itself
- Model training and fine-tuning
- General prompt engineering unrelated to software development

### Principles

1. **Humans own intent and accountability.** Agents execute; humans define goals, accept results and are
   responsible for what ships.
2. **Verification over trust.** Every agent output must be checkable — by tests, builds, linters, evals or
   review. Work that cannot be verified is not done.
3. **Enforce deterministically where possible.** Rules that must always hold belong in the harness
   (permissions, hooks, CI), not only in natural-language instructions.
4. **Context is a scarce resource.** What enters the context window is designed deliberately: lean instruction
   files, on-demand loading, isolation via subagents.
5. **Least privilege and reversibility.** Agents get only the access they need; prefer actions that can be
   undone, and gate irreversible or outward-facing actions.
6. **Small, observable steps.** Work in increments that can be inspected, tested and rolled back.
7. **Evidence over opinion.** Practices are backed by sources, experiments or evals, and re-validated as tools
   change.
8. **Vendor-neutral core, vendor-specific adapters.** Principles and practices are stated independent of a tool;
   tool-specific implementations are layered on top.
9. **Dogfooding.** This repository applies its own practices to itself.

## Consequences

- New content is checked against the scope; out-of-scope material is rejected or linked externally.
- Each principle will be elaborated in `docs/principles/` with rationale and examples.
- Practices must reference the principle(s) they implement; a practice contradicting a principle requires a new
  ADR.
- Principles 7 and 8 imply ongoing maintenance: tool-specific content needs periodic re-verification.
