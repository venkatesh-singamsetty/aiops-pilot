# Troubleshooting, Real Issues Faced & Lessons Learned

> **Policy**: Only **actual** issues encountered during live implementation and validation are recorded below—never fabricated.

---

## Actual Issues Encountered & Resolved (Start to Current)

| ID | Stage / Component | Symptom / Root Cause | Verified Fix |
| :--- | :--- | :--- | :--- |
| **ISSUE-001** | Terraform / Checkov | Checkov `3.3.0` ignored `# checkov:skip` placed *above* module `resource` blocks and flagged unresolved `var.allowed_api_cidrs` (`CKV_AWS_38`). | Moved skips *inside* `resource` blocks and added Terraform `validation` rejecting `0.0.0.0/0` (`0` failed checks). |
| **ISSUE-002** | K8s RBAC / Jenkins | `config-reload-init` sidecar hit `403 Forbidden` listing `configmaps` in `jenkins-system` (`rbac.create: false`). | Added `configmaps` (`get`, `list`, `watch`) to Role `jenkins-agent-manager` in `jenkins-rbac.yaml`. |
| **ISSUE-003** | Jenkins Plugins | `init` container failed (`requires Jenkins >= 2.528.1` vs `2.479.3`, plus stale plugin pins). | Upgraded to chart `5.15.20` + Jenkins LTS `2.580.3-jdk21` and fetched all 12 exact plugin versions from `plugins.jenkins.io/api/plugin/<name>`. |
| **ISSUE-004** | Jenkins CasC | `ConfiguratorConflictException` on `numExecutors: 0` between chart `defaultConfig: true` and `casc/jenkins.yaml`. | Set `controller.JCasC.defaultConfig: false` and consolidated `securityRealm` + `authorizationStrategy` into `casc/jenkins.yaml`. |
| **ISSUE-005** | Jenkins 2.580 CasC | `UnknownAttributesException: excludeClientIPFromCrumb` (removed in Jenkins 2.5x). | Removed legacy `crumbIssuer` block; controller reached `2/2 Running` (`HTTP 200` on `/login` & `/prometheus/`). |
| **ISSUE-006** | Observability PSA / Grafana | `node-exporter` blocked by `baseline` PSA (needs host `/proc`, `/sys`, `hostNetwork`); Grafana timed out at `250m/256Mi`. | Set `observability` PSA to `privileged` (keeping `jenkins-system`/`argocd` at `baseline`) and bumped Grafana limits to `500m/512Mi`. |
| **ISSUE-007** | Loki / Tempo | `loki-0` crashed (`mkdir /var/loki: read-only file system`) when persistence was off; Grafana Tempo datasource pointed to `:3100` instead of `:3200`. | Enabled `2Gi` `standard` PVC for Loki (`readOnlyRootFilesystem: true` intact) and fixed Tempo URL to `:3200`. |
| **ISSUE-008** | Ansible 2.20 / Roles | `community.general.yaml` callback removed in Ansible `2.20`; lazy `lookup('pipe', 'date ...')` in `vars:` drifted timestamps across tasks; `roles_path` failed when invoked from repo root. | Switched `ansible.cfg` to `stdout_callback = default` + `result_format = yaml`, froze `archive_name` via `set_fact`, and ran `ansible-playbook` from `ansible/`. |
| **ISSUE-009** | Gitleaks / Ansible | Gitleaks flagged `"admin:{{ jenkins_pass }}"` in Ansible `curl` command as `curl-auth-user`. | Passed `JENKINS_PASS` via Ansible `environment:` (`-u "admin:${JENKINS_PASS}"`) -> `0` leaks with no `.gitleaksignore` needed. |
| **ISSUE-010** | Jenkins CasC Job DSL | YAML folded scalar (`script: >`) collapsed lines so the leading `//` comment swallowed `organizationFolder('github-org-scan')`. | Changed to literal block scalar (`script: \|`); Org Scan auto-discovered all 4 `jenkinspilot`-tagged repos with `0` initial builds. |
| **ISSUE-011** | Demo Python Pipeline | `pytest` in `demo-python` failed with `ModuleNotFoundError: No module named 'myapp'` on `src/` layout. | Added `pyproject.toml` with `[tool.pytest.ini_options] pythonpath = ["src"]`; pipeline passed (`SUCCESS`). |
| **ISSUE-012** | Grafana Traces Drilldown | **Drilldown -> Traces** returned `500 Internal Server Error: error finding generators: empty ring` because Tempo's `metricsGenerator` was disabled. | Enabled `tempo.metricsGenerator.enabled: true` (`local-blocks`, `span-metrics`, `service-graphs`) in `tempo/values-local.yaml` -> Traces Drilldown populated cleanly. |
| **ISSUE-013** | Terraform / Checkov ALB IAM | Checkov `CKV_AWS_289` flagged wildcard resource on `iam:CreateServiceLinkedRole` in ALB Controller IAM policy. | Scoped resource to `arn:aws:iam::*:role/aws-service-role/elasticloadbalancing.amazonaws.com/AWSServiceRoleForElasticLoadBalancing` with `iam:AWSServiceName` condition -> `0` Checkov failures. |

---

## Key Lessons Learned
1. **Local-First Paid Off Immediately**: All 13 real integration, security, and pipeline issues were caught and resolved locally on Kind at **\$0 AWS spend**.
2. **Disable Chart `defaultConfig` for Standalone CasC**: Gives one clean, conflict-free `casc/jenkins.yaml` across Local, Dev, and Prod.
3. **Stateless Jenkins Shrinks Backups by Orders of Magnitude**: Excluding workspaces/artifacts and backing up only `builds/`, `nextBuildNumber`, and encryption keys yielded a **38 KB** encrypted archive that restored cleanly in seconds.
4. **Always Freeze Timestamps in Ansible `set_fact`**: Lazy `vars:` lookup expressions re-evaluate per task and can drift across seconds between archive creation and checksum verification.
5. **Grafana Traces Drilldown Requires Tempo `metricsGenerator`**: Basic trace search works in Explore without it, but the Drilldown UI queries Tempo's metrics generator ring (`local-blocks`, `span-metrics`, `service-graphs`).
6. **Avoid `envsubst` Dependency on macOS**: `gettext` isn't pre-installed on macOS; using POSIX `sed` in bootstrap scripts keeps macOS, Linux, and Windows Git Bash zero-friction.
