# Skill: Helm Development

> Reusable project instruction file (not an autonomous runtime).

- **Purpose**: Author portable Helm values and charts using a shared base plus thin `local` and `aws` overlays.
- **Scope**: `kubernetes/jenkins/`, `kubernetes/argocd/`, and `kubernetes/observability/`.
- **Inputs**: Upstream pinned chart version, base workload config, and environment differences.
- **Expected Outputs**: `values.yaml` (shared base), `values-local.yaml`, and `values-aws.yaml` that render cleanly with `helm template`.
- **Rules**:
  - Pin exact chart versions and container image tags (multi-arch `arm64`/`amd64`).
  - Keep `values-local.yaml` and `values-aws.yaml` minimal—only override storage, ingress, credentials, retention, and resource limits where required.
  - Never hardcode secrets in values files.
- **Validation Steps**:
  1. `helm template <release> <chart> --version <ver> -f values.yaml -f values-local.yaml | kubeconform -strict -ignore-missing-schemas`
  2. `helm template <release> <chart> --version <ver> -f values.yaml -f values-aws.yaml | kubeconform -strict -ignore-missing-schemas`
- **Documentation Responsibilities**: Update `docs/deployment/helm-guide.md`.
