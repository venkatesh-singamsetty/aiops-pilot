"""AIOpsPilot AI Ops Portal — FastAPI Backend."""

import json
import os
from pathlib import Path

from fastapi import FastAPI
from fastapi.responses import FileResponse, StreamingResponse
from fastapi.staticfiles import StaticFiles
from pydantic import BaseModel

from app import agent, tools as ops

app = FastAPI(title="AIOpsPilot AI Ops Portal", version="1.1.0")

STATIC_DIR = Path(__file__).parent / "static"
app.mount("/static", StaticFiles(directory=STATIC_DIR), name="static")

PLATFORM_CATALOG = [
    {"tool": "Jenkins LTS", "version": "2.580.3-jdk21-r1 (chart 5.15.20)", "role": "Stateless CI/CD controller (CasC, 23 pre-baked plugins, 4 dynamic K8s agents, GitHub topic Org Scan)"},
    {"tool": "Argo CD", "version": "chart 10.20.12", "role": "GitOps continuous reconciliation with explicit per-env pins (local/dev/prod)"},
    {"tool": "Prometheus", "version": "kube-prometheus-stack 96.9.1", "role": "Metrics scraping (Jenkins /prometheus/, kube-state-metrics, Node Exporter)"},
    {"tool": "Grafana", "version": "kube-prometheus-stack 96.9.1", "role": "Unified MELT dashboards, Explore & Drilldown UI"},
    {"tool": "Loki", "version": "chart 6.24.0", "role": "Single-binary log aggregation (24h retention, persistent PVC)"},
    {"tool": "Tempo", "version": "chart 1.16.0", "role": "Distributed trace storage + metricsGenerator (1Gi PVC, OTLP gRPC 4317)"},
    {"tool": "Grafana Alloy", "version": "chart 0.11.0", "role": "Unified log shipper (-> Loki) and OpenTelemetry collector (-> Tempo)"},
    {"tool": "Terraform & Ansible", "version": "TF 1.14.3 / Ansible 2.20", "role": "AWS EKS 1.36 Graviton IaC + AES-256 build-history-only backup & DR"},
    {"tool": "AI Ops Portal", "version": "FastAPI + LangGraph + MCP", "role": "Live platform status dashboard + OpenAI troubleshooting agent with MCP tools"},
]


class ChatRequest(BaseModel):
    message: str
    thread_id: str = "default"


@app.get("/healthz")
def healthz():
    return {"status": "ok", "environment": ops.ENVIRONMENT_NAME}


@app.get("/")
def index():
    return FileResponse(STATIC_DIR / "index.html")


@app.get("/api/overview")
def api_overview(window: str = "1h"):
    health = ops.check_platform_health()
    builds = ops.list_jenkins_builds(window=window)
    pods = ops.list_k8s_pods("all")
    traces = ops.search_tempo_traces(limit=10, window=window)
    prom_up = ops.query_prometheus('up{job="jenkins"}')
    prom_alerts = ops.get_prometheus_alerts()
    resources = ops.get_cluster_resources()
    dr_status = ops.get_dr_backup_status()

    down_services = [s["name"] for s in health.get("services", []) if s["status"] != "UP"]
    unhealthy_pods = [f'{p["namespace"]}/{p["name"]}' for p in pods.get("pods", []) if not p.get("healthy")]
    # Top incident banner is strictly for platform/infra outages (DOWN services/URLs or unhealthy pods).
    # Failed CI builds are triaged inline inside the Jenkins Builds tab to avoid alert fatigue.
    alerts = []
    if down_services:
        alerts.append(f"Services DOWN/DEGRADED: {', '.join(down_services)}")
    if unhealthy_pods:
        alerts.append(f"Unhealthy K8s Pods: {', '.join(unhealthy_pods)}")
    if prom_alerts.get("firing_count", 0) > 0:
        firing_names = [a["name"] for a in prom_alerts.get("firing", [])[:5]]
        alerts.append(f"Prometheus Alerts Firing: {', '.join(firing_names)}")

    return {
        "environment": ops.ENVIRONMENT_NAME,
        "window": window,
        "openai_configured": bool(os.getenv("OPENAI_API_KEY", "").strip()),
        "openai_model": os.getenv("OPENAI_MODEL", "gpt-4o-mini"),
        "alerts": alerts,
        "prom_alerts": prom_alerts,
        "resources": resources,
        "dr_status": dr_status,
        "health": health,
        "builds": builds,
        "pods": pods,
        "traces_count": traces.get("count", 0),
        "jenkins_scrape_up": bool(
            prom_up.get("results") and prom_up["results"][0].get("value", [0, "0"])[1] == "1"
        ),
        "catalog": PLATFORM_CATALOG,
    }


@app.get("/api/logs/pod")
def api_pod_logs(namespace: str, pod: str, tail: int = 120, container: str | None = None):
    return {
        "source": f"pod/{namespace}/{pod}",
        "logs": ops.get_k8s_pod_logs(
            namespace=namespace,
            pod_name=pod,
            tail_lines=min(tail, 300),
            container=container,
        ),
    }


@app.get("/api/logs/jenkins")
def api_jenkins_logs(repo: str, branch: str = "main", build: str = "lastBuild"):
    return {
        "source": f"jenkins/{repo}/{branch}#{build}",
        "logs": ops.get_jenkins_build_log(repo=repo, branch=branch, build_number=build),
    }


@app.post("/api/chat")
def api_chat(req: ChatRequest):
    return agent.run_chat(message=req.message, thread_id=req.thread_id)


@app.post("/api/chat/stream")
def api_chat_stream(req: ChatRequest):
    def event_gen():
        for evt in agent.stream_chat(message=req.message, thread_id=req.thread_id):
            yield f"data: {json.dumps(evt)}\n\n"

    return StreamingResponse(
        event_gen(),
        media_type="text/event-stream",
        headers={"Cache-Control": "no-cache", "X-Accel-Buffering": "no"},
    )
