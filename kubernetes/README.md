# Kubernetes — GitOps, Jenkins CasC, MELT Observability & Portal Manifests

Declarative Kubernetes manifests and Helm overlays designed to run identically on **Local Kind** (`aiopspilot-local`) and **AWS EKS** (`dev` / `prod`).

## Layout

| Path | Purpose |
| :--- | :--- |
| `kind-config.yaml` | Local Kind cluster (`v1.36.4`) with ports `80/443` mapped for `ingress-nginx` |
| `namespaces/` | Isolated namespaces: `jenkins-system`, `argocd`, `observability` |
| `rbac/` & `security/` | Least-privilege ServiceAccounts, RBAC, and NetworkPolicies |
| `storage/` | AWS EKS encrypted `gp3` StorageClass |
| `ingress/` | `local-ingress.yaml` (Kind Nginx) and `aws-ingress.yaml` (Shared AWS HTTPS ALB) |
| `argocd/` | Argo CD Helm values + per-env Application manifests (`local`, `dev`, `prod`) with explicit chart version pins |
| `jenkins/` | Reusable base Helm values + JCasC (`base/casc/jenkins.yaml`) + `values-{local,dev,prod}.yaml` overlays |
| `observability/` | MELT stack configs: `prometheus/` (alerts + Alertmanager → Slack), `grafana/` (dashboards), `loki/`, `tempo/`, `alloy/` |
| `portal/` | AI Ops Portal read-only RBAC + Deployment/Service (`deployment.yaml`) |

## Variables & Secrets

- **Non-secret config** (`DOMAIN_NAME`, `GITHUB_OWNER`, `GITHUB_REPO`, `GITHUB_TOPIC`, `ADMIN_EMAIL`) is synced from [`../aiopspilot.env`](../aiopspilot.env) via `./scripts/apply-config.sh`.
- **Secrets are never stored in Git**. They are created as Kubernetes Secrets at deploy time by `scripts/local-up.sh` / `scripts/aws-bootstrap-k8s.sh`:
  - `jenkins-admin-credentials` (`jenkins-system`)
  - `jenkins-github-credentials` (`jenkins-system`)
  - `portal-openai-secret` (`jenkins-system`, optional)
  - `grafana-admin-credentials` (`observability`)
  - `alertmanager-slack-secret` (`observability`, optional)

Full guides: [`docs/deployment_and_gitops.md`](../docs/deployment_and_gitops.md) · [`docs/jenkins_casc.md`](../docs/jenkins_casc.md) · [`docs/observability.md`](../docs/observability.md)
