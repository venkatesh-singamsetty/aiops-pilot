"""Model Context Protocol (MCP) Server exposing read-only JenkinsPilot Ops tools.

Run standalone (stdio):   python -m app.mcp_server
Also shared directly by the LangGraph AI Ops agent inside the Portal.
"""

import json

from mcp.server.mcpserver import MCPServer

from app import tools as ops

mcp = MCPServer("aiops-pilot-mcp")


@mcp.tool()
def mcp_check_platform_health() -> str:
    """Check UP/DOWN status and latency of Jenkins, Argo CD, Grafana, Prometheus, Loki, and Tempo."""
    return json.dumps(ops.check_platform_health(), indent=2)


@mcp.tool()
def mcp_list_jenkins_builds(window: str = "24h") -> str:
    """List Jenkins GitHub Org Scan builds and stats for a timeframe ('15m', '1h', '6h', '24h', '7d', 'all')."""
    return json.dumps(ops.list_jenkins_builds(window=window), indent=2)


@mcp.tool()
def mcp_get_jenkins_build_log(repo: str, branch: str = "main", build_number: str = "lastBuild") -> str:
    """Get the last 80 lines of console log for a Jenkins pipeline build (e.g. repo='demo-go')."""
    return ops.get_jenkins_build_log(repo=repo, branch=branch, build_number=build_number)


@mcp.tool()
def mcp_list_k8s_pods(namespace: str = "all") -> str:
    """List Kubernetes pods, readiness, and restart counts in jenkins-system, argocd, or observability."""
    return json.dumps(ops.list_k8s_pods(namespace=namespace), indent=2)


@mcp.tool()
def mcp_get_k8s_pod_logs(namespace: str, pod_name: str, tail_lines: int = 60) -> str:
    """Get recent container logs from a Kubernetes pod for troubleshooting."""
    return ops.get_k8s_pod_logs(namespace=namespace, pod_name=pod_name, tail_lines=tail_lines)


@mcp.tool()
def mcp_query_prometheus(promql: str) -> str:
    """Run an instant PromQL query against Prometheus (e.g. up{job=\"jenkins\"})."""
    return json.dumps(ops.query_prometheus(promql=promql), indent=2)


@mcp.tool()
def mcp_query_loki_logs(logql: str = '{namespace="jenkins-system"}', limit: int = 25) -> str:
    """Query recent container logs from Loki using LogQL."""
    return json.dumps(ops.query_loki_logs(logql=logql, limit=limit), indent=2)


@mcp.tool()
def mcp_search_tempo_traces(service_name: str = "jenkins-controller", limit: int = 10, window: str = "1h") -> str:
    """Search recent OpenTelemetry build traces in Tempo."""
    return json.dumps(ops.search_tempo_traces(service_name=service_name, limit=limit, window=window), indent=2)


@mcp.tool()
def mcp_get_jenkins_queue() -> str:
    """Inspect Jenkins build queue for stuck or waiting builds and blocking reasons."""
    return json.dumps(ops.get_jenkins_queue(), indent=2)


@mcp.tool()
def mcp_list_jenkins_agents() -> str:
    """List Jenkins controller/agent nodes, online/offline status, and executor utilization."""
    return json.dumps(ops.list_jenkins_agents(), indent=2)


@mcp.tool()
def mcp_list_jenkins_plugins() -> str:
    """List installed Jenkins plugins, versions, disabled plugins, and available updates."""
    return json.dumps(ops.list_jenkins_plugins(), indent=2)


@mcp.tool()
def mcp_get_k8s_events(namespace: str = "all", warning_only: bool = True) -> str:
    """List recent Kubernetes Warning/Error events (OOMKilled, ImagePullBackOff, probe failures)."""
    return json.dumps(ops.get_k8s_events(namespace=namespace, warning_only=warning_only), indent=2)


@mcp.tool()
def mcp_list_k8s_pvcs(namespace: str = "all") -> str:
    """List PersistentVolumeClaims (Bound/Pending status, capacity, StorageClass)."""
    return json.dumps(ops.list_k8s_pvcs(namespace=namespace), indent=2)


@mcp.tool()
def mcp_list_k8s_ingresses() -> str:
    """List all Kubernetes Ingress hosts and classes across platform namespaces."""
    return json.dumps(ops.list_k8s_ingresses(), indent=2)


@mcp.tool()
def mcp_list_argocd_apps() -> str:
    """List Argo CD Applications, GitOps sync status, health status, and pinned targetRevisions."""
    return json.dumps(ops.list_argocd_apps(), indent=2)


@mcp.tool()
def mcp_list_grafana_status() -> str:
    """Check Grafana API health, version, and database status."""
    return json.dumps(ops.list_grafana_status(), indent=2)


if __name__ == "__main__":
    mcp.run()
