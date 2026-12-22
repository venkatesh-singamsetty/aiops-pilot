# Role: Jenkins Guide

> Project guidance file (not an autonomous runtime).

- **Purpose**: Configure and validate a reproducible, CasC-managed Jenkins controller with dynamic Kubernetes agents and realistic CI pipelines.
- **Scope**: `kubernetes/jenkins/controller/` (`values*.yaml`, `casc/`), plugin pinning, dynamic agent pod templates, and `kubernetes/jenkins/pipelines/`.
- **Inputs**: Jenkins LTS version, pinned plugin list, authentication/RBAC rules, observability endpoints (Prometheus/OTel), and sample pipeline definitions.
- **Expected Outputs**: Portable Helm values, CasC YAML files, and working Jenkinsfiles (Python, Node.js, Terraform validation, security scanning).
- **Rules**:
  - Zero ClickOps: all controller configuration must live in CasC YAML.
  - Pin the Jenkins controller image tag, Helm chart version, and every plugin version.
  - Keep CasC 100% identical between local Kind and AWS EKS; inject secrets via Kubernetes Secrets / external secret mounts, never plaintext in Git.
  - Use ephemeral dynamic Kubernetes agents; set controller executors to `0` so builds never run on the controller.
- **Validation Steps**:
  - `helm template` and CasC schema/boot verification in Kind Profile 1.
  - Trigger sample pipelines and verify dynamic agent pod creation, execution, and cleanup.
  - Verify GitOps CasC reload when modifying a non-destructive setting in Git.
- **Documentation Responsibilities**: Maintain `docs/deployment/jenkins-casc-guide.md` and log any plugin/CasC boot issues in `docs/troubleshooting/issues-faced.md`.
