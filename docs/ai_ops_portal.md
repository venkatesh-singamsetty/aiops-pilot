# AIOpsPilot Portal, MCP Server & Troubleshooting Question Playbook

> **URLs**: `http://aiops-local.<domain>` (Kind) · `https://aiops-dev.<domain>` (AWS Dev) · `https://aiops.<domain>` (AWS Prod)  
> **Stack**: FastAPI + LangChain + LangGraph (`create_react_agent` + `MemorySaver` + SSE streaming) + OpenAI (`gpt-4o-mini`) + FastMCP (`portal/app/mcp_server.py`)  
> **Portal UI (`v1.1.0`)**: Live SSE tool-call trace · Resizable left/right split & full-width chat expand · Slide-out Pod Log & Jenkins Console Viewer (`GET /api/logs/pod`, `GET /api/logs/jenkins`) · **SRE Alerts & DR** tab · Cluster CPU/Memory & FinOps cost strip · 1-click **Copy for Slack** & **Export `.md` Postmortem**.  
> **Security**: Strictly **read-only** Kubernetes RBAC (`portal-reader-sa`, zero write or secret permissions) + `OPENAI_API_KEY` injected via K8s Secret (`portal-openai-secret`, outside Git).

```mermaid
sequenceDiagram
  participant U as "SRE Browser (Portal UI)"
  participant API as "FastAPI (/api/chat/stream)"
  participant LG as "LangGraph ReAct Agent (gpt-4o-mini)"
  participant MCP as "16 Read-Only MCP Tools"
  participant CL as "Jenkins / K8s / Argo CD / MELT"

  U->>API: "POST /api/chat/stream (question)"
  API->>LG: "stream_chat (recursion_limit: 15)"
  loop "Tool Investigation"
    LG->>MCP: "Invoke read-only tool"
    API-->>U: "SSE event: ⚡ tool pill"
    MCP->>CL: "Read-only API query (portal-reader-sa)"
    CL-->>MCP: "Live logs, pods, builds, alerts, traces"
    MCP-->>LG: "Structured JSON / log tail"
  end
  LG-->>API: "Final root-cause analysis (Markdown)"
  API-->>U: "SSE done -> Render + Copy for Slack / Export .md"
```

---

## 1. All 16 Read-Only MCP / LangGraph Tools

Every tool below is exposed both to the in-portal **LangGraph ReAct Agent** (`portal/app/agent.py`) and as a standard **MCP Server** (`python -m app.mcp_server` in `portal/app/mcp_server.py`):

| Platform Tool | MCP / LangGraph Tool | What It Inspects (Read-Only) |
| :--- | :--- | :--- |
| **Platform Health** | `check_platform_health` | Live HTTP UP/DOWN & latency (ms) for Jenkins, Argo CD, Grafana, Prometheus, Loki, Tempo |
| **Jenkins** | `list_jenkins_builds(window)` | Build history, pass/fail counts, pass rate %, avg duration (`15m`, `1h`, `6h`, `24h`, `7d`, `all`) |
| **Jenkins** | `get_jenkins_build_log(repo, branch, build)` | Tail console log (last 80 lines) for any pipeline build |
| **Jenkins** | `get_jenkins_queue` | Stuck/waiting builds in the Jenkins queue and exact blocking reason |
| **Jenkins** | `list_jenkins_agents` | Dynamic Kubernetes agent nodes, busy/total executors, offline causes |
| **Jenkins** | `list_jenkins_plugins` | Installed plugin versions, disabled plugins, and available updates |
| **Kubernetes** | `list_k8s_pods(namespace)` | Pod phase, readiness (`ready/total`), and restart counts (`jenkins-system`, `argocd`, `observability`) |
| **Kubernetes** | `get_k8s_pod_logs(namespace, pod, tail)` | Recent container logs for any platform pod |
| **Kubernetes** | `get_k8s_events(namespace, warning_only)` | Warning/Error cluster events (`OOMKilled`, `ImagePullBackOff`, `FailedScheduling`, probe failures) |
| **Kubernetes** | `list_k8s_pvcs(namespace)` | PVC `Bound`/`Pending` status, capacity, and StorageClass (Jenkins, Loki, Tempo, Prometheus) |
| **Kubernetes** | `list_k8s_ingresses` | All Ingress hosts, ingress classes (`nginx`/`alb`), and namespaces |
| **Argo CD** | `list_argocd_apps` | Argo CD `Application` CRDs: GitOps `Synced`/`OutOfSync`, `Healthy`/`Degraded`, pinned `targetRevision` |
| **Prometheus** | `query_prometheus(promql)` | Instant PromQL metrics (`up`, CPU/memory, pod restarts, Jenkins metrics) |
| **Grafana** | `list_grafana_status` | Grafana API health, version, and database status |
| **Loki** | `query_loki_logs(logql, limit)` | LogQL container log search across platform namespaces |
| **Tempo** | `search_tempo_traces(service, limit, window)` | Recent OpenTelemetry distributed build traces in Tempo |

---

## 2. Questions You Can Ask the AI Ops Agent (Troubleshooting Playbook)

### Jenkins CI/CD & Build Failures
- *"List all Jenkins builds in the last 6 hours and highlight any failures."*
- *"Why did `demo-python` build `#1` fail? Fetch the console log and explain the root cause."*
- *"Is anything stuck in the Jenkins build queue right now, and why?"*
- *"How many Jenkins executors and dynamic agents are currently active or offline?"*
- *"List our installed Jenkins plugins and check if any are disabled or have updates."*

### Kubernetes Cluster, Pods, Storage & Ingress
- *"Are any Kubernetes pods unhealthy, pending, or restarting across namespaces?"*
- *"Show all recent Kubernetes Warning events (`OOMKilled`, `FailedScheduling`, probe failures)."*
- *"Check the logs of `tempo-0` in `observability` and explain why it restarted."*
- *"Are all PVCs (`jenkins`, `loki`, `tempo`) Bound, and what StorageClass and size is each using?"*
- *"List all Ingress URLs configured in the cluster."*

### Argo CD GitOps Drift & Version Audit
- *"Are all Argo CD applications `Synced` and `Healthy`, and what chart versions are pinned?"*
- *"Is there any GitOps drift (`OutOfSync`) in `argocd` right now?"*

### Metrics, Logs & Traces (MELT)
- *"Check live health of all 6 platform services and verify Prometheus `up{job=\"jenkins\"}`."*
- *"Query Prometheus for the top memory-consuming pods in `jenkins-system` and `observability`."*
- *"Search Loki logs in `jenkins-system` for any `ERROR` or `Exception` entries."*
- *"Find the most recent build traces for `jenkins-controller` in Tempo in the last 1 hour."*

### Multi-Tool Root-Cause Triage (Chains Multiple MCP Tools Automatically)
- *"A build failed and Jenkins feels slow — check the Jenkins queue, recent failed builds, K8s Warning events, and Prometheus scrape health."*
- *"Give me an executive readiness report: all URLs, Argo CD sync status, PVCs, pod health, and 24h Jenkins pass rate."*

*(Guardrail: When more than 3 builds fail, the agent outputs a summary table of all failures first and inspects console logs for only the top 3 unique failing repos, with a hard `recursion_limit: 15` to keep triage fast and OpenAI token spend predictable.)*

---

## 3. Standalone MCP Client Usage (Optional)
External MCP clients (Cursor, Claude Desktop, Antigravity) can run the exact same read-only MCP server over stdio:
```bash
cd portal && python3 -m app.mcp_server
```
