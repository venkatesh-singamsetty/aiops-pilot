# Jenkins CasC, Dynamic Agents & Topic Org Scan

## 1. Single Source of Truth (`casc/jenkins.yaml`)
- **File**: [kubernetes/jenkins/base/casc/jenkins.yaml](../kubernetes/jenkins/base/casc/jenkins.yaml)
- **Helm Base & Multi-Controller Overlays**: [base/values.yaml](../kubernetes/jenkins/base/values.yaml) + `kubernetes/jenkins/controllers/controller-main/values-{local,dev,prod}.yaml` (`jenkins/jenkins` chart `5.15.20`, Jenkins LTS `2.580.3-jdk21`, `JCasC.defaultConfig: false`).
- **12 Pinned Plugins**: `kubernetes`, `workflow-aggregator`, `git`, `configuration-as-code`, `job-dsl`, `credentials-binding`, `prometheus`, `opentelemetry`, `timestamper`, `ansicolor`, `github-branch-source`, `basic-branch-build-strategies`.
- **Stateless Design**: `numExecutors: 0` on the controller; all builds run on ephemeral Kubernetes agent pods (`golang`, `java`, `python`, `nodejs`) under minimal ServiceAccount `jenkins-agent-sa`.

## 2. GitHub Topic Auto-Discovery Org Scan Job (Only Job Configured)
`organizationFolder('github-org-scan')` in `casc/jenkins.yaml` scans `venkatesh-singamsetty` using `github-token` (injected via local K8s Secret `jenkins-github-credentials`, outside Git):
- Filters repositories by GitHub topic **`jenkinspilot`** containing a `Jenkinsfile`.
- Uses `buildStrategies { skipInitialBuildOnFirstBranchIndexing() }` so provisioning/initial scan discovers repos cleanly **without triggering automatic builds**.

## 3. Live-Validated Repositories on Dynamic K8s Agents
| Repository | Dynamic Agent Image | Build Result |
| :--- | :--- | :--- |
| `demo-go` | `golang:1.23-alpine` (`go test` + `go build`) | ✅ `#1 SUCCESS` |
| `demo-java` | `eclipse-temurin:21-jdk` (`./gradlew test build`) | ✅ `#1 SUCCESS` |
| `demo-node` | `node:22-alpine` (`npm test`) | ✅ `#1 SUCCESS` |
| `demo-python` | `python:3.12-slim` (`PYTHONPATH=src pytest -v`) | ✅ `#2 SUCCESS` |
