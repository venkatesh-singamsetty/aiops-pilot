# Skill: AIOps Portal, LangGraph Agent & MCP Server Development

## Purpose
Develop, secure, and validate the **AIOpsPilot Portal** (`portal/`) — FastAPI live status dashboard, 16 read-only MCP tools (`portal/app/mcp_server.py`), and LangGraph + OpenAI ReAct troubleshooting agent (`portal/app/agent.py`).

## Scope
- `portal/app/{main,tools,agent,mcp_server}.py`
- `portal/app/static/index.html`
- `portal/Dockerfile` & `kubernetes/portal/{rbac,deployment}.yaml`
- `.github/workflows/build-portal.yml`

## Rules
1. **Strictly Read-Only**: Never add write/delete/restart K8s RBAC verbs or mutating MCP tools.
2. **Zero Secrets in Git**: `OPENAI_API_KEY` comes from `portal-openai-secret` (K8s Secret / GitHub Secret); Jenkins credentials come from `jenkins-admin-credentials`.
3. **Bounded Agent Execution**: Keep `recursion_limit: 15`, triage-first rule for >3 failed builds, and `state_modifier=SYSTEM_PROMPT` (never duplicate `SystemMessage` per turn).
4. **URL & XSS Safety**: URL-encode dynamic Jenkins path params (`urllib.parse.quote`) and HTML-escape Markdown output in `index.html`.
5. **Multi-Arch & Local Parity**: Build locally with `docker build -t jenkinspilot-portal:local portal/ && kind load ...`; AWS EKS pulls multi-arch (`arm64`/`amd64`) from GHCR.

## Validation
```bash
python3 -m py_compile portal/app/*.py
docker build -t jenkinspilot-portal:local portal/
curl -s -H "Host: aiops-local.<domain>" http://127.0.0.1/healthz
curl -s -H "Host: aiops-local.<domain>" "http://127.0.0.1/api/overview?window=1h"
```

## Documentation Responsibility
Keep `docs/ai_ops_portal.md` updated whenever MCP tools or troubleshooting capabilities change.
