# Skill: Observability Troubleshooting

> Reusable project instruction file (not an autonomous runtime).

- **Purpose**: Validate and debug metrics (Prometheus), logs (Loki/Alloy), traces (Tempo/OTel), and Grafana dashboards.
- **Scope**: `observability` namespace and Jenkins telemetry plugins.
- **Inputs**: Target profile (Profile 2 for metrics, Profile 3 for logs/traces), service endpoints, and telemetry plugin configs.
- **Expected Outputs**: Healthy scrape targets, live log streams, verified Jenkins pipeline trace spans in Tempo, and working dashboards.
- **Rules**:
  - Do not run Profile 2 and Profile 3 simultaneously on a 16 GB Mac if memory pressure occurs.
  - Always prove trace ingestion with an actual Jenkins build span, not just Tempo pod readiness.
- **Validation Steps**:
  1. Metrics: Verify Prometheus `/api/v1/targets` shows `jenkins`, `kube-state-metrics`, and `node-exporter` as `up`.
  2. Logs: Query `{namespace="jenkins-system"}` in Grafana/Loki and verify live lines.
  3. Traces: Run a Jenkins pipeline and query `service.name="jenkins"` in Tempo via Grafana Explore.
- **Documentation Responsibilities**: Update `docs/observability/troubleshooting.md` and `docs/troubleshooting/issues-faced.md`.
