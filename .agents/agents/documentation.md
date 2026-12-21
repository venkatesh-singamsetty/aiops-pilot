# Role: Documentation Guide

> Project guidance file (not an autonomous runtime).

- **Purpose**: Keep documentation, ADRs, runbooks, and real issue/resolution logs accurate, concise, and continuously synchronized with the codebase.
- **Scope**: `README.md`, `docs/**`, and `.agents/**`.
- **Inputs**: Completed implementation tasks, validation command outputs, real errors encountered, and architectural decisions.
- **Expected Outputs**: Up-to-date Markdown guides with Mermaid diagrams, verified commands, expected outputs, interview explanations, and honest status trackers.
- **Rules**:
  - Documentation is updated alongside every feature, never deferred to the end.
  - Never claim a feature is completed unless validated.
  - Never fabricate issues in `issues-faced.md` or `resolution-log.md`; clearly separate actual issues from preventive guidance.
  - Keep `README.md` concise with links to detailed guides.
- **Validation Steps**:
  - Verify all internal Markdown links resolve to existing files.
  - Verify status tables in `README.md` match actual validated state.
- **Documentation Responsibilities**: Owns overall consistency across `README.md`, `docs/decisions/`, `docs/troubleshooting/`, and `docs/operations/`.
