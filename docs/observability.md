# Full MELT Observability Guide (Metrics, Logs, Traces)

> **Status**: All 3 pillars (Metrics, Logs, Traces) + Alertmanager → Slack **validated live on Kind**.

```mermaid
flowchart LR
  J["Jenkins Controller + Agents"] -- "/prometheus/ metrics" --> PROM["Prometheus (kube-prometheus-stack)"]
  K8S["K8s Pods & Nodes"] -- "KSM + Node Exporter" --> PROM
  K8S -- "Pod stdout logs" --> ALLOY["Grafana Alloy"]
  J -- "OTLP gRPC :4317 traces" --> ALLOY
  ALLOY --> LOKI["Loki (2Gi PVC, 24h)"]
  ALLOY --> TEMPO["Tempo (1Gi PVC, 24h)"]
  PROM -- "6 SRE PrometheusRules" --> AM["Alertmanager"]
  AM -- "Webhook Secret" --> SLACK["Slack #alerts"]
  PROM --> GRAF["Grafana Unified MELT UI"]
  LOKI --> GRAF
  TEMPO --> GRAF
  PROM --> PORTAL["AIOpsPilot Portal (16 MCP Tools)"]
  LOKI --> PORTAL
  TEMPO --> PORTAL
```

---

## Tool-by-Tool Configuration Summary

| Tool | Role | Config File | Enabled | Intentionally Disabled (Cost / RAM) | Retention & Storage |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Prometheus** | Metrics scraping, TSDB & Alertmanager | [prometheus/values-local.yaml](../kubernetes/observability/prometheus/values-local.yaml) + `values-{dev,prod}.yaml` | `15s` scrape interval, custom `jenkins` scrape job (`/prometheus/`), KSM, Node Exporter, Alertmanager → Slack `#alerts` | `kubeEtcd`, `kubeControllerManager`, `kubeScheduler` | Local: `24h` (`emptyDir`)<br>AWS: `3d` (`10Gi` `gp3-encrypted`) |
| **Grafana** | Unified MELT UI & Dashboards | [prometheus/values-local.yaml](../kubernetes/observability/prometheus/values-local.yaml) + [jenkins-dashboard-cm.yaml](../kubernetes/observability/grafana/jenkins-dashboard-cm.yaml) | Auto-provisioned Prometheus (default), **Loki** (`:3100`), **Tempo** (`:3200`) datasources; dashboard sidecar (`grafana_dashboard=1`) | Anonymous auth, SMTP alerting | Local: `emptyDir`<br>AWS: `5Gi` `gp3-encrypted` |
| **Node Exporter** | Node CPU/RAM/Disk/Net metrics | [prometheus/values-local.yaml](../kubernetes/observability/prometheus/values-local.yaml) | DaemonSet in `observability` (requires `privileged` PSA for host `/proc`, `/sys`) | Heavy optional collectors | Scraped by Prometheus |
| **kube-state-metrics** | K8s Pod/Deploy/PVC state metrics | [prometheus/values-local.yaml](../kubernetes/observability/prometheus/values-local.yaml) | Deployment (`25m/64Mi` req, `100m/128Mi` lim) | Custom resource state metrics | Scraped by Prometheus |
| **Loki** | Log aggregation | [loki/values-local.yaml](../kubernetes/observability/loki/values-local.yaml) | `SingleBinary` mode, TSDB `v13` schema, compactor retention, `readOnlyRootFilesystem: true` | `auth_enabled`, distributed `read`/`write`/`backend`, `gateway`, `minio`, caches, `lokiCanary` | `24h` (`2Gi` PVC: `standard` local / `gp3-encrypted` AWS) |
| **Tempo** | Distributed trace storage | [tempo/values-local.yaml](../kubernetes/observability/tempo/values-local.yaml) | Single-binary, OTLP gRPC (`4317`) & HTTP (`4318`), `metricsGenerator` (`local-blocks`, `span-metrics`, `service-graphs`) for Grafana Traces Drilldown | Multi-tenant auth, S3 object backend (learning default) | `24h` (`1Gi` PVC: `standard` local / `gp3-encrypted` AWS) |
| **Grafana Alloy** | Unified Log + Trace Collector | [alloy/values-local.yaml](../kubernetes/observability/alloy/values-local.yaml) | Single Deployment (`1` replica); K8s pod log discovery for `jenkins-system`, `observability`, `argocd` -> Loki; OTLP receiver (`4317`/`4318`) -> Tempo | Host-wide DaemonSet scraping of `kube-system` | Stateless forwarder |
| **Jenkins OTel Plugin** | Build & stage trace emitter | [casc/jenkins.yaml](../kubernetes/jenkins/base/casc/jenkins.yaml) | `openTelemetry` pointing to `http://alloy.observability.svc.cluster.local:4317`, `serviceName: jenkins-controller`, exports OTel env vars to agents | Sampling drop (captures 100% of builds) | Pushed via OTLP gRPC |

---

## 1. Profile 2 — Metrics (Prometheus + Grafana + KSM + Node Exporter)

### Deploy (Local Kind)
```bash
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts && helm repo update prometheus-community
helm upgrade --install kube-prometheus-stack prometheus-community/kube-prometheus-stack \
  --namespace observability --version 96.9.1 \
  -f kubernetes/observability/prometheus/values-local.yaml --wait --timeout 5m
kubectl apply -f kubernetes/observability/grafana/jenkins-dashboard-cm.yaml
```
*(For AWS EKS, `scripts/aws-bootstrap-k8s.sh` automatically layers `-f kubernetes/observability/prometheus/values-${ENV_NAME}.yaml` for `gp3-encrypted` PVCs and `3d` retention.)*

### What Was Configured
- **Jenkins Metrics**: Jenkins exposes `/prometheus/` (via `prometheus` plugin configured in `casc/jenkins.yaml`). Prometheus scrapes `jenkins-controller.jenkins-system.svc.cluster.local:8080/prometheus/` every `15s`.
- **Pre-Built Dashboard**: [jenkins-dashboard-cm.yaml](../kubernetes/observability/grafana/jenkins-dashboard-cm.yaml) is labeled `grafana_dashboard: "1"` so Grafana's sidecar auto-loads **AIOpsPilot Platform Overview** (health, executor utilization, build queue, JVM memory, HTTP latency).
- **Slack Alert Notifications**: Alertmanager (`~32Mi`) is enabled in [prometheus/values-local.yaml](../kubernetes/observability/prometheus/values-local.yaml) and routes only platform alerts (those carrying a `component` label) to Slack `#alerts`; default kube-prometheus noise is dropped. The webhook lives in K8s Secret `alertmanager-slack-secret` (key `webhook_url`) and GitHub Secret `SLACK_WEBHOOK_URL`, never in Git. On AWS, `aws-bootstrap-k8s.sh` recreates the Secret from `SLACK_WEBHOOK_URL`. Rotate it by regenerating the webhook in the Slack app and re-running the `kubectl create secret ... --dry-run=client -o yaml | kubectl apply -f -` and `gh secret set` commands.
- **Declarative SRE Alert Rules**: [alerts.yaml](../kubernetes/observability/prometheus/alerts.yaml) (`PrometheusRule` CRD) defines 6 platform alerts (`JenkinsControllerDown`, `JenkinsBuildQueueStuck`, `JenkinsHighJVMMemory`, `PlatformPodCrashLooping`, `PlatformPodNotReady`, `PlatformPVCNearFull`) evaluated live by Prometheus and visible in both **Prometheus → Alerts** and **Grafana → Alerting**.

### Verify
- Grafana: `http://grafana-local.<domain>` (Explore -> Prometheus -> `up{job="jenkins"}` = `1`)
- Prometheus: `http://prometheus-local.<domain>/targets` (`jenkins` target = `UP`)

---

## 2. Profile 3 — Logs & Traces (Loki + Tempo + Grafana Alloy)

### Deploy (Local Kind)
```bash
helm repo add grafana https://grafana.github.io/helm-charts && helm repo update grafana
helm upgrade --install loki grafana/loki --namespace observability --version 6.24.0 \
  -f kubernetes/observability/loki/values-local.yaml --wait --timeout 3m
helm upgrade --install tempo grafana/tempo --namespace observability --version 1.16.0 \
  -f kubernetes/observability/tempo/values-local.yaml --wait --timeout 3m
helm upgrade --install alloy grafana/alloy --namespace observability --version 0.11.0 \
  -f kubernetes/observability/alloy/values-local.yaml --wait --timeout 3m
```

### What Was Configured
- **Logs Pipeline**: `Kubernetes Pods (jenkins-system, argocd, observability)` -> **Grafana Alloy** (`discovery.kubernetes` + `loki.source.kubernetes`) -> **Loki** (`:3100/loki/api/v1/push`) -> **Grafana Explore / Drilldown -> Logs**.
- **Traces Pipeline**: **Jenkins OTel Plugin** -> **Grafana Alloy** (`otelcol.receiver.otlp` on `:4317`) -> **Tempo** (`:4317` ingest, `:3200` query) -> **Grafana Explore / Drilldown -> Traces**.
- **Traces Drilldown Support**: Tempo's `metricsGenerator` (`local-blocks`, `span-metrics`, `service-graphs`) is enabled so Grafana's **Drilldown -> Traces** tab renders span rates and service graphs without `empty ring` errors.

### Observed Live Proof
- **Loki**: Ingesting live logs from `argocd`, `jenkins-system` (including ephemeral `golang`/`java`/`node`/`python` agent pods), and `observability`.
- **Tempo**: Real Jenkins build traces captured (`rootServiceName: jenkins-controller`, `BUILD` spans with per-stage durations).

---

## Interview Explanation
*"Instead of running separate log shippers and trace collectors, we use **Grafana Alloy** as a single lightweight telemetry pipeline: it tails pod logs for our platform namespaces into single-binary **Loki** and forwards Jenkins OpenTelemetry build spans over OTLP gRPC into **Tempo** (with `metricsGenerator` enabled for Grafana Traces Drilldown), keeping local RAM under 1.5 GB while preserving full MELT correlation."*
