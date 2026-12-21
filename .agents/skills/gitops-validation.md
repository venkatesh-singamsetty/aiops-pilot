# Skill: GitOps Validation (Argo CD)

> Reusable project instruction file (not an autonomous runtime).

- **Purpose**: Ensure Argo CD Applications cleanly reconcile Git state into `jenkins-system` and `observability` with zero manual drift.
- **Scope**: `kubernetes/argocd/` and all Argo CD-managed workloads.
- **Inputs**: Git repo URL/branch, target environment overlay (`local` or `aws`), and profile selection.
- **Expected Outputs**: Healthy, synced Argo CD Applications and verified Git-driven reconciliation.
- **Rules**:
  - Keep Argo CD Application manifests declarative in Git (App-of-Apps pattern).
  - Enable `prune` and `selfHeal` thoughtfully (document exceptions during maintenance/restore).
  - Never drift production/AWS state with manual `kubectl apply` or `helm upgrade`.
- **Validation Steps**:
  1. `kubectl get applications -n argocd` shows `Synced` and `Healthy`.
  2. Push a benign Git change (e.g., CasC systemMessage), observe automatic/triggered Argo CD sync, and verify in Jenkins.
- **Documentation Responsibilities**: Update `docs/deployment/argocd-gitops-guide.md`.
