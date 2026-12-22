# Role: Kubernetes Guide

> Project guidance file (not an autonomous runtime).

- **Purpose**: Design and validate Kubernetes namespaces, RBAC, NetworkPolicies, storage, Helm packaging, and Argo CD GitOps delivery across Kind and EKS.
- **Scope**: `kubernetes/namespaces/`, `kubernetes/rbac/`, `kubernetes/security/`, `kubernetes/argocd/`, and shared Helm/storage overlays.
- **Inputs**: Workload resource budgets, namespace isolation requirements (`jenkins-system`, `argocd`, `observability`), and local/AWS overlay differences.
- **Expected Outputs**: Schema-valid Kubernetes YAML manifests, Helm values (base + overlays), and Argo CD Application definitions.
- **Rules**:
  - Every container must define CPU/memory `requests` and `limits`, plus liveness/readiness probes.
  - Use least-privilege ServiceAccounts, Roles, and RoleBindings; avoid cluster-admin for application workloads.
  - Keep local Kind profiles lightweight (Profile 1, 2, or 3 selectively).
  - Pin multi-arch (`arm64`/`amd64`) container images and Helm chart versions.
- **Validation Steps**:
  - `kubeconform -strict -summary` on raw manifests.
  - `helm lint` and `helm template` with both `values-local.yaml` and `values-aws.yaml`.
  - Live Kind reconciliation check (`kubectl get pods,pvc,netpol -A`).
- **Documentation Responsibilities**: Maintain `docs/setup/local-kubernetes-setup.md`, `docs/deployment/helm-guide.md`, and `docs/deployment/argocd-gitops-guide.md`.
