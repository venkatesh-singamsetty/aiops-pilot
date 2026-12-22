# AIOpsPilot AI Ops Portal (FastAPI + LangGraph + FastMCP)

Lightweight, read-only Agentic AI Ops web portal and MCP server backed by **16 read-only observability tools** spanning Jenkins, Kubernetes, Argo CD, Prometheus, Grafana, Loki, and Tempo.

## Layout

| Path | Purpose |
| :--- | :--- |
| `Dockerfile` | Multi-arch (`amd64`/`arm64`) non-root container image published to GHCR |
| `requirements.txt` | Python dependencies (FastAPI, LangGraph, OpenAI, FastMCP, Kubernetes client) |
| `app/main.py` | FastAPI web app, health endpoints, dashboard API, and chat endpoint |
| `app/agent.py` | LangGraph ReAct agent (`gpt-4o-mini`, `MemorySaver`, `recursion_limit: 15`) |
| `app/mcp_server.py` | FastMCP server exposing the 16 read-only platform tools |
| `app/tools.py` | Shared live query functions for Jenkins, K8s, Argo CD, Prometheus, Loki, Tempo |
| `app/static/` | Single-page live operations dashboard UI |

## Variables & Secrets

- In Kubernetes (Kind / EKS), non-secret env vars (`DOMAIN_NAME`, `HOST_SUFFIX`, `URL_SCHEME`, `ENVIRONMENT_NAME`, `OPENAI_MODEL`) come from [`kubernetes/portal/deployment.yaml`](../kubernetes/portal/deployment.yaml), and secrets (`JENKINS_USER`, `JENKINS_PASSWORD`, `OPENAI_API_KEY`) come from Kubernetes Secrets.
- For standalone local development outside Kind, source the root `.env`:

```bash
set -a && source .env && set +a
cd portal && uvicorn app.main:app --reload --port 8000
```

Full guide: [`docs/ai_ops_portal.md`](../docs/ai_ops_portal.md)
