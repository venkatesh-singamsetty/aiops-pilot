# Skill: Jenkins Pipeline Development

> Reusable project instruction file (not an autonomous runtime).

- **Purpose**: Build reliable, declarative Jenkinsfiles that execute on ephemeral Kubernetes dynamic agents.
- **Scope**: `kubernetes/jenkins/pipelines/` (Python, Node.js, Terraform validation, and security scanning pipelines).
- **Inputs**: Dynamic agent pod templates, pinned tool container images, and build/test/scan stages.
- **Expected Outputs**: Declarative `Jenkinsfile` definitions that run end-to-end on Kind and EKS without host dependencies.
- **Rules**:
  - Use explicit pod template labels matching CasC definitions.
  - Pin multi-arch tool container images (`python`, `node`, `hashicorp/terraform`, security scanners).
  - Never echo secrets in build logs; use Jenkins credentials bindings.
- **Validation Steps**:
  1. Trigger each pipeline in Kind Profile 1.
  2. Confirm dynamic agent pod spawns in `jenkins-system`, executes stages, and terminates cleanly.
  3. Confirm build status, logs (Loki), metrics (Prometheus), and traces (Tempo) are captured.
- **Documentation Responsibilities**: Document pipeline usage and expected outputs in `docs/deployment/jenkins-casc-guide.md`.
