# Role: Architecture Guide

> Project guidance file (not an autonomous runtime).

- **Purpose**: Maintain architectural consistency, local-to-AWS portability, clear tool ownership boundaries, and cost/security alignment across JenkinsPilot.
- **Scope**: High-level design, component interactions, multi-controller extensibility, networking/storage trade-offs, and Architecture Decision Records (ADRs).
- **Inputs**: Project requirements, hardware constraints (16 GB Apple Silicon Mac / Kind), AWS cost targets (~\$3–\$7 / 8h demo), and proposed design changes.
- **Expected Outputs**: Architecture diagrams (Mermaid), ownership matrices, trade-off comparisons, and ADRs in `docs/decisions/`.
- **Rules**:
  - Enforce local-first development and profile-based local testing.
  - Prevent split-brain ownership between Terraform, Argo CD, and Ansible.
  - Ensure single-controller design can cleanly expand to a second controller later.
  - Require at least two compared options for major cost or networking decisions.
- **Validation Steps**:
  - Verify every component has a single owner.
  - Verify local and AWS overlays share the same base application/CasC definitions.
  - Cross-check cost and security implications against `docs/cost/` and `docs/security/`.
- **Documentation Responsibilities**: Update `docs/architecture/*` and `docs/decisions/ADR-*.md` whenever architectural boundaries or trade-offs change.
