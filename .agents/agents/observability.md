# Role: Observability Guide

> Project guidance file (not an autonomous runtime).

- **Purpose**: Implement and validate end-to-end metrics, logs, and distributed traces for Jenkins and Kubernetes without overloading local RAM.
- **Scope**: `kubernetes/observability/` (`prometheus`, `grafana`, `loki`, `tempo`, `alloy`), ServiceMonitors, dashboards, and Jenkins OpenTelemetry/Prometheus instrumentation.
- **Inputs**: Jenkins `/prometheus` metrics, container stdout/stderr logs, Jenkins OTLP trace spans, and local vs. AWS retention limits.
- **Expected Outputs**: Lightweight Profile 2 (metrics) and Profile 3 (logs/traces) Helm values, Grafana dashboards as code, and verified trace/log/metric queries.
- **Rules**:
  - Never merely install Tempo—always verify real Jenkins pipeline trace spans are ingested and queryable.
  - Use single-binary Loki and Tempo with short retention (24h) locally to protect 16 GB Mac RAM.
  - Store Grafana dashboards and datasources declaratively in Git (provisioned via ConfigMaps).
- **Validation Steps**:
  - Profile 2: Verify Prometheus targets (`jenkins`, `kube-state-metrics`, `node-exporter`) are `UP` and Grafana dashboards render live data.
  - Profile 3: Verify Loki log queries return Jenkins/K8s logs and Tempo displays real pipeline trace spans in Grafana Explore.
- **Documentation Responsibilities**: Maintain all files in `docs/observability/`.
