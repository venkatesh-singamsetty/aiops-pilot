"""JenkinsPilot AI Ops Portal — FastAPI Backend."""

import os
from pathlib import Path

from fastapi import FastAPI
from fastapi.responses import FileResponse
from fastapi.staticfiles import StaticFiles
from pydantic import BaseModel

from app import agent, tools as ops

app = FastAPI(title="JenkinsPilot AI Ops Portal", version="1.0.0")

STATIC_DIR = Path(__file__).parent / "static"
app.mount("/static", StaticFiles(directory=STATIC_DIR), name="static")

PLATFORM_CATALOG = [
    {"tool": "Jenkins LTS", "version": "2.580.3-jdk21 (chart 5.15.20)", "role": "Stateless CI/CD controller (CasC, 12 pinned plugins, 4 dynamic K8s agents, GitHub topic Org Scan)"},
    {"tool": "Argo CD", "version": "chart 10.20.12", "role": "GitOps continuous reconciliation with explicit per-env pins (local/dev/prod)"},
    {"tool": "Prometheus", "version": "kube-prometheus-stack 96.9.1", "role": "Metrics scraping (Jenkins /prometheus/, kube-state-metrics, Node Exporter)"},
    {"tool": "Grafana", "version": "kube-prometheus-stack 96.9.1", "role": "Unified MELT dashboards, Explore & Drilldown UI"},
    {"tool": "Loki", "version": "chart 6.24.0", "role": "Single-binary log aggregation (24h retention, persistent PVC)"},
    {"tool": "Tempo", "version": "chart 1.16.0", "role": "Distributed trace storage + metricsGenerator (1Gi PVC, OTLP gRPC 4317)"},
    {"tool": "Grafana Alloy", "version": "chart 0.11.0", "role": "Unified log shipper (-> Loki) and OpenTelemetry collector (-> Tempo)"},
    {"tool": "Terraform & Ansible", "version": "TF 1.14.3 / Ansible 2.20", "role": "AWS EKS 1.31 Graviton IaC + AES-256 build-history-only backup & DR"},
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

    down_services = [s["name"] for s in health.get("services", []) if s["status"] != "UP"]
    unhealthy_pods = [f'{p["namespace"]}/{p["name"]}' for p in pods.get("pods", []) if not p.get("healthy")]
    # Top incident banner is strictly for platform/infra outages (DOWN services/URLs or unhealthy pods).
    # Failed CI builds are triaged inline inside the Jenkins Builds tab to avoid alert fatigue.
    alerts = []
    if down_services:
        alerts.append(f"Services DOWN/DEGRADED: {', '.join(down_services)}")
    if unhealthy_pods:
        alerts.append(f"Unhealthy K8s Pods: {', '.join(unhealthy_pods)}")

    return {
        "environment": ops.ENVIRONMENT_NAME,
        "window": window,
        "openai_configured": bool(os.getenv("OPENAI_API_KEY", "").strip()),
        "openai_model": os.getenv("OPENAI_MODEL", "gpt-4o-mini"),
        "alerts": alerts,
        "health": health,
        "builds": builds,
        "pods": pods,
        "traces_count": traces.get("count", 0),
        "jenkins_scrape_up": bool(
            prom_up.get("results") and prom_up["results"][0].get("value", [0, "0"])[1] == "1"
        ),
        "catalog": PLATFORM_CATALOG,
    }


@app.post("/api/chat")
def api_chat(req: ChatRequest):
    return agent.run_chat(message=req.message, thread_id=req.thread_id)
