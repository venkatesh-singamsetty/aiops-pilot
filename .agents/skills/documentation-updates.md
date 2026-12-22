# Skill: Documentation Updates

> Reusable project instruction file (not an autonomous runtime).

- **Purpose**: Keep every architectural doc, ADR, runbook, status table, and issue log accurate as code evolves.
- **Scope**: `README.md` and all files under `docs/`.
- **Inputs**: Code changes, validation outputs, real errors encountered, and architectural decisions.
- **Expected Outputs**: Updated Markdown docs following the project template (Purpose, Architecture, Configuration, Implementation, Commands, Validation, Expected Output, Troubleshooting, Security, Cost, Interview Explanation).
- **Rules**:
  - Update docs in the same commit/PR as the code change.
  - Never mark unvalidated features as complete.
  - Never invent issues in `issues-faced.md` or `resolution-log.md`.
- **Validation Steps**:
  1. Check all internal Markdown links resolve.
  2. Confirm `README.md` status table matches verified phase progress.
- **Documentation Responsibilities**: Applies to all `docs/**` and `README.md`.
