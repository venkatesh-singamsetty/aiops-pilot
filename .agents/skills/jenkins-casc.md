# Skill: Jenkins Configuration as Code (CasC)

> Reusable project instruction file (not an autonomous runtime).

- **Purpose**: Define and validate declarative Jenkins configuration so controllers are 100% reproducible without manual UI steps.
- **Scope**: `kubernetes/jenkins/controller/casc/` and CasC sections of `values.yaml`.
- **Inputs**: Security realm, authorization matrix, Kubernetes cloud & pod templates, Prometheus/OTel settings, and seed jobs.
- **Expected Outputs**: Validated CasC YAML fragments that load cleanly on Jenkins startup and reload via GitOps.
- **Rules**:
  - Keep CasC identical across local Kind and AWS EKS; use `${SECRET_VAR}` or file-based secret substitution for credentials.
  - Set `numExecutors: 0` on the controller so all builds run on dynamic Kubernetes agents.
  - Pin every plugin version required by CasC directives.
- **Validation Steps**:
  1. Deploy/sync controller in Kind Profile 1 and inspect controller startup logs for CasC errors.
  2. Verify Jenkins UI/API reflects configured security, Kubernetes cloud, and jobs.
  3. Modify a safe CasC field in Git, sync via Argo CD, and confirm live reload.
- **Documentation Responsibilities**: Update `docs/deployment/jenkins-casc-guide.md`.
