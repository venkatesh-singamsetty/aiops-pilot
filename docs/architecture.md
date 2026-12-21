# Architecture & Design Decisions (ADRs)

## 1. High-Level Architecture
JenkinsPilot is built **local-first** on Kind (macOS/Windows, \$0 spend) and deploys identically to **AWS EKS** using shared base manifests + thin environment overlays.

- **Namespaces**: `jenkins-system` (Jenkins controller `controller-main`, dynamic K8s agent pods, PVC, RBAC), `argocd` (GitOps controller), `observability` (Prometheus, Grafana, Loki, Tempo, Alloy, KSM, Node Exporter).
- **Multi-Controller Ready**: All Helm values, CasC, PVCs, RBAC, and Argo CD Applications are scoped by controller name so adding a second controller later requires parameterizing, not refactoring.

## 2. Strict Tool Ownership Boundaries

| Tool | Owns (Single Source of Truth) | Must NOT Own |
| :--- | :--- | :--- |
| **Terraform** | AWS VPC, EKS, IAM/Pod Identity, S3, Route 53/ACM, Budgets, core EKS add-ons (state outside EKS via native S3 lockfile). | Jenkins Helm release, CasC, Argo CD apps, observability workloads. |
| **Argo CD + Helm** | All in-cluster platform workloads (`jenkins-system`, `observability`, RBAC, NetworkPolicies) with base + `local`/`aws` overlays. | AWS cloud infra or sequential backup/restore workflows. |
| **Jenkins CasC** | 100% of Jenkins internal config (`kubernetes/jenkins/controller/casc/jenkins.yaml`) — zero ClickOps. | Cluster infra or PVC provisioning. |
| **Ansible** | Imperative Day-2 operations: quiet-down stateless backup, clean-PVC restore, post-deploy verify, pre-destroy checks. | Declarative cloud infra or continuous K8s reconciliation. |

## 3. Local vs. AWS Overlay Matrix

| Concern | Shared Base | Local (`local`) | AWS (`aws`) |
| :--- | :--- | :--- | :--- |
| **Jenkins & CasC** | Pinned LTS `2.580.3-jdk21`, 11 pinned plugins, `casc/jenkins.yaml`, `0` executors | Local K8s Secret (outside Git) | EKS Pod Identity + Secrets outside Git |
| **Storage** | `/var/jenkins_home` PVC | `standard` (`local-path`, 5Gi) | `gp3-encrypted` (EBS CSI, 20Gi) |
| **Ingress** | Hostname routing (`jenkins/argocd/grafana.<domain>`) | Kind `ingress-nginx` (`:80`) | AWS ALB + free ACM TLS (`:443`) |
| **Backups** | Ansible quiet-down -> build history + keys -> AES-256 -> SHA256 | Local `./backups/` (gitignored) | Encrypted AWS S3 (`SSE-S3 AES256`) |

## 4. Architecture Decision Records (ADRs)

### ADR-001: Local-First Development with Kind Profiles *(Accepted — Architecture & Foundation)*
Build and validate everything locally on Kind (capped at 4 CPU / 6 GB RAM in Docker Desktop) using 3 selective profiles (Core, Metrics, Logs/Traces) before provisioning AWS EKS. Keeps development at \$0 and enforces portability.

### ADR-002: Single Jenkins Controller Initially *(Accepted — Architecture & Foundation)*
Deploy one controller (`numExecutors: 0`, all builds on ephemeral K8s agents) scoped cleanly by name so a second controller can be added without refactoring.

### ADR-003: Stateless Jenkins + Encrypted S3 Build-History Backups *(Accepted — Architecture & Foundation)*
Treat Jenkins as stateless (config & jobs in Git via CasC + Org Scan; workspaces & artifacts excluded). Back up **only** `jobs/**/builds/`, `nextBuildNumber`, and Jenkins encryption keys (`secret.key`, `secrets/master.key`, `secrets/hudson.util.Secret`) via Ansible quiet-down -> AES-256 -> S3/local instead of crash-consistent EBS snapshots.

### ADR-004: Strict Tool Ownership Boundaries *(Accepted — Architecture & Foundation)*
Prevent split-brain drift by keeping Terraform on AWS infra, Argo CD on in-cluster workloads, CasC on Jenkins internals, and Ansible on Day-2 operational workflows.

### ADR-005: Profile-Based MELT Observability with Live Trace Verification *(Accepted — Architecture & Foundation)*
Run Prometheus/Grafana (Profile 2) and single-binary Loki/Tempo/Alloy with 24h local retention (Profile 3), explicitly verified by running a Jenkins build and querying real build spans in Tempo.
