"""LangGraph + LangChain OpenAI ReAct Troubleshooting Agent for AIOpsPilot."""

import json
import os
from typing import Any

from langchain_core.messages import HumanMessage
from langchain_core.tools import tool
from langchain_openai import ChatOpenAI
from langgraph.checkpoint.memory import MemorySaver
from langgraph.prebuilt import create_react_agent

from app import tools as ops

SYSTEM_PROMPT = """You are the AIOpsPilot AI Ops Assistant — a Senior DevOps, Kubernetes, and Jenkins SRE.
You have live read-only MCP/platform tools connected to this cluster:
- Jenkins controller API (list builds, read build console logs)
- Kubernetes API (list pods, read pod logs across jenkins-system, argocd, observability)
- Prometheus (PromQL metrics)
- Loki (LogQL container logs)
- Tempo (OpenTelemetry build traces)
- Live URL health checks

Rules:
1. Always call the relevant live tool(s) before answering questions about current builds, pods, errors, logs, or health.
2. Never fabricate build numbers, pod names, or log lines.
3. If MORE than 3 builds failed: first show a concise summary table of ALL failed builds (grouped by repo/branch), then fetch console logs for ONLY the 3 most recent unique failing repos/builds to keep triage fast and token-efficient, and ask if the user wants deeper logs for any other build.
4. Keep answers concise, structured with bullet points or markdown tables, and suggest exact next troubleshooting steps when an issue is found.
5. You are strictly read-only — never claim to have restarted pods or modified cluster state."""


@tool
def check_platform_health() -> str:
    """Check UP/DOWN status and response latency for Jenkins, Argo CD, Grafana, Prometheus, Loki, and Tempo."""
    return json.dumps(ops.check_platform_health())


@tool
def list_jenkins_builds(window: str = "24h") -> str:
    """List Jenkins Org Scan builds (including past failures) for a timeframe: '15m', '1h', '6h', '24h', '7d', or 'all'."""
    return json.dumps(ops.list_jenkins_builds(window=window))


@tool
def get_jenkins_build_log(repo: str, branch: str = "main", build_number: str = "lastBuild") -> str:
    """Fetch the last 80 lines of console log for a Jenkins build (repos: demo-go, demo-java, demo-node, demo-python)."""
    return ops.get_jenkins_build_log(repo=repo, branch=branch, build_number=build_number)


@tool
def list_k8s_pods(namespace: str = "all") -> str:
    """List Kubernetes pods, readiness, and restarts across jenkins-system, argocd, and observability."""
    return json.dumps(ops.list_k8s_pods(namespace=namespace))


@tool
def get_k8s_pod_logs(namespace: str, pod_name: str, tail_lines: int = 60) -> str:
    """Read recent container logs from a Kubernetes pod."""
    return ops.get_k8s_pod_logs(namespace=namespace, pod_name=pod_name, tail_lines=tail_lines)


@tool
def query_prometheus(promql: str) -> str:
    """Run an instant PromQL query against Prometheus (e.g. up{job="jenkins"})."""
    return json.dumps(ops.query_prometheus(promql=promql))


@tool
def query_loki_logs(logql: str = '{namespace="jenkins-system"}', limit: int = 20) -> str:
    """Query recent logs from Loki using LogQL."""
    return json.dumps(ops.query_loki_logs(logql=logql, limit=limit))


@tool
def search_tempo_traces(service_name: str = "jenkins-controller", limit: int = 10, window: str = "1h") -> str:
    """Search recent OpenTelemetry build traces in Tempo."""
    return json.dumps(ops.search_tempo_traces(service_name=service_name, limit=limit, window=window))


@tool
def get_jenkins_queue() -> str:
    """Inspect Jenkins build queue for stuck or waiting jobs and why they are blocked."""
    return json.dumps(ops.get_jenkins_queue())


@tool
def list_jenkins_agents() -> str:
    """List Jenkins dynamic Kubernetes agents, executor counts, and offline reasons."""
    return json.dumps(ops.list_jenkins_agents())


@tool
def list_jenkins_plugins() -> str:
    """List installed Jenkins plugins, pinned versions, disabled plugins, and available updates."""
    return json.dumps(ops.list_jenkins_plugins())


@tool
def get_k8s_events(namespace: str = "all", warning_only: bool = True) -> str:
    """Fetch recent Kubernetes Warning/Error events (OOMKilled, ImagePullBackOff, FailedScheduling, probe failures)."""
    return json.dumps(ops.get_k8s_events(namespace=namespace, warning_only=warning_only))


@tool
def list_k8s_pvcs(namespace: str = "all") -> str:
    """List PersistentVolumeClaims (Bound/Pending, capacity, StorageClass) for Jenkins, Loki, Tempo, Prometheus."""
    return json.dumps(ops.list_k8s_pvcs(namespace=namespace))


@tool
def list_k8s_ingresses() -> str:
    """List all Kubernetes Ingress hosts and classes across platform namespaces."""
    return json.dumps(ops.list_k8s_ingresses())


@tool
def list_argocd_apps() -> str:
    """List Argo CD Applications, GitOps sync status (Synced/OutOfSync), health, and pinned versions."""
    return json.dumps(ops.list_argocd_apps())


@tool
def list_grafana_status() -> str:
    """Check Grafana API health, version, and database status."""
    return json.dumps(ops.list_grafana_status())


AGENT_TOOLS = [
    check_platform_health,
    list_jenkins_builds,
    get_jenkins_build_log,
    get_jenkins_queue,
    list_jenkins_agents,
    list_jenkins_plugins,
    list_k8s_pods,
    get_k8s_pod_logs,
    get_k8s_events,
    list_k8s_pvcs,
    list_k8s_ingresses,
    list_argocd_apps,
    query_prometheus,
    list_grafana_status,
    query_loki_logs,
    search_tempo_traces,
]

_MEMORY = MemorySaver()
_AGENT = None


def _get_agent():
    global _AGENT
    api_key = os.getenv("OPENAI_API_KEY", "").strip()
    if not api_key:
        return None
    if _AGENT is None:
        model = os.getenv("OPENAI_MODEL", "gpt-4o-mini")
        llm = ChatOpenAI(model=model, temperature=0.1, api_key=api_key)
        _AGENT = create_react_agent(
            llm,
            tools=AGENT_TOOLS,
            prompt=SYSTEM_PROMPT,
            checkpointer=_MEMORY,
        )
    return _AGENT


def run_chat(message: str, thread_id: str = "default") -> dict[str, Any]:
    """Run a user troubleshooting query through the LangGraph ReAct agent."""
    agent = _get_agent()
    if agent is None:
        return {
            "reply": (
                "**OpenAI API key is not configured yet.**\n\n"
                "Create the Kubernetes Secret outside Git and restart the portal pod:\n"
                "```bash\n"
                "kubectl -n jenkins-system create secret generic portal-openai-secret \\\n"
                "  --from-literal=OPENAI_API_KEY=\"sk-...\"\n"
                "kubectl -n jenkins-system rollout restart deploy/aiops-pilot-portal\n"
                "```\n"
                "All live health checks, build tables, and cluster metrics above work without an API key."
            ),
            "tools_used": [],
            "openai_configured": False,
        }

    config = {"configurable": {"thread_id": thread_id}, "recursion_limit": 15}
    result = agent.invoke(
        {"messages": [HumanMessage(content=message)]},
        config=config,
    )
    messages = result.get("messages", [])
    # Only collect tools called during this turn (after the latest HumanMessage)
    last_human_idx = 0
    for idx, msg in enumerate(messages):
        if isinstance(msg, HumanMessage):
            last_human_idx = idx
    tools_used = []
    for msg in messages[last_human_idx:]:
        for tc in getattr(msg, "tool_calls", None) or []:
            name = tc.get("name")
            if name and name not in tools_used:
                tools_used.append(name)

    final_reply = messages[-1].content if messages else "No response generated."
    return {
        "reply": final_reply,
        "tools_used": tools_used,
        "openai_configured": True,
    }


def stream_chat(message: str, thread_id: str = "default"):
    """Stream live MCP tool-call progress and the final reply as event dicts (for SSE)."""
    agent = _get_agent()
    if agent is None:
        yield {
            "type": "done",
            "reply": (
                "**OpenAI API key is not configured yet.**\n\n"
                "Create the Kubernetes Secret outside Git and restart the portal pod:\n"
                "```bash\n"
                "kubectl -n jenkins-system create secret generic portal-openai-secret \\\n"
                "  --from-literal=OPENAI_API_KEY=\"sk-...\"\n"
                "kubectl -n jenkins-system rollout restart deploy/aiops-pilot-portal\n"
                "```\n"
                "All live health checks, build tables, log viewers, and cluster metrics work without an API key."
            ),
            "tools_used": [],
            "openai_configured": False,
        }
        return

    config = {"configurable": {"thread_id": thread_id}, "recursion_limit": 15}
    tools_used: list[str] = []
    final_reply = "No response generated."

    try:
        for chunk in agent.stream(
            {"messages": [HumanMessage(content=message)]},
            config=config,
            stream_mode="updates",
        ):
            for _node, update in chunk.items():
                msgs = update.get("messages") or []
                for msg in msgs:
                    tool_calls = getattr(msg, "tool_calls", None) or []
                    for tc in tool_calls:
                        name = tc.get("name")
                        if name:
                            if name not in tools_used:
                                tools_used.append(name)
                            yield {"type": "tool", "name": name}
                    content = getattr(msg, "content", None)
                    if content and not tool_calls and getattr(msg, "type", "") == "ai":
                        final_reply = content
        yield {
            "type": "done",
            "reply": final_reply,
            "tools_used": tools_used,
            "openai_configured": True,
        }
    except Exception as exc:
        yield {
            "type": "done",
            "reply": f"**AI Ops Agent error:** `{exc}`",
            "tools_used": tools_used,
            "openai_configured": True,
        }
