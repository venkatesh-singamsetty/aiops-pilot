# ⚡ AIOpsPilot Quickstart

Choose your target environment — both paths start from the exact same **1-file configuration** ([`jenkinspilot.env`](jenkinspilot.env)):

```bash
git clone https://github.com/venkatesh-singamsetty/aiops-pilot.git
cd aiops-pilot

# 1. Edit your domain, GitHub org/repo, and email in jenkinspilot.env
# 2. Sync all Kubernetes, Argo CD, Ansible, and Terraform files automatically
./scripts/apply-config.sh
```

---

## 💻 Path 1 — Run Locally on Kind (\$0 AWS Spend)

Best for local development, learning, and testing all 5 URLs (`*-local.<domain>`) on a 16 GB Mac or Windows (WSL2).

- **Full step-by-step guide + reusability checklist**: [**docs/local_deployment.md**](docs/local_deployment.md)
- **Fast launch**:
  ```bash
  ./scripts/setup-tools-macos.sh   # or .\scripts\setup-tools-windows.ps1 -ConfigureHosts
  ./scripts/local-up.sh
  ```
- **Clean teardown**: `./scripts/local-down.sh`

---

## ☁️ Path 2 — Deploy to AWS EKS (`dev` & `prod`, ~\$1.60 / 8h Demo)

Deploy with **1 shared ALB**, **free wildcard ACM TLS**, **Route 53**, **EKS `1.31` Graviton Spot**, and **keyless GitHub OIDC**.

- **Full step-by-step guide + reusability checklist**: [**docs/aws_deployment.md**](docs/aws_deployment.md)
- **One-time bootstrap**:
  ```bash
  ./scripts/bootstrap-oidc.sh
  ./scripts/setup-github-envs.sh
  ```
- **Deploy**: Trigger **GitHub Actions → `Deploy / Destroy AWS EKS Platform`** (`dev` from any branch, `prod` from `main`) or run `./scripts/deploy-aws.sh dev`.
- **Clean teardown (\$0 spend)**: Trigger `action: destroy` in GitHub Actions or run `./scripts/destroy-aws.sh dev`.

---

## 🔍 Validate Before Committing

```bash
./scripts/validate-local.sh
```
