"""Live platform observability & troubleshooting tools shared by FastAPI, MCP Server, and LangGraph."""

import os
import time
from typing import Any
from urllib.parse import quote

import httpx
from kubernetes import client, config

ENVIRONMENT_NAME = os.getenv("ENVIRONMENT_NAME", "local-kind")
DOMAIN_NAME = os.getenv("DOMAIN_NAME", "example.com")
HOST_SUFFIX = os.getenv("HOST_SUFFIX", "-local")
URL_SCHEME = os.getenv("URL_SCHEME", "http")

JENKINS_INTERNAL_URL = os.getenv(
    "JENKINS_INTERNAL_URL",
    "http://jenkins-controller.jenkins-system.svc.cluster.local:8080",
)
ARGOCD_INTERNAL_URL = os.getenv(
    "ARGOCD_INTERNAL_URL",
    "http://argocd-server.argocd.svc.cluster.local:80",
)
GRAFANA_INTERNAL_URL = os.getenv(
    "GRAFANA_INTERNAL_URL",
    "http://kube-prometheus-stack-grafana.observability.svc.cluster.local:80",
)
PROMETHEUS_INTERNAL_URL = os.getenv(
    "PROMETHEUS_INTERNAL_URL",
    "http://kube-prometheus-stack-prometheus.observability.svc.cluster.local:9090",
)
LOKI_INTERNAL_URL = os.getenv(
    "LOKI_INTERNAL_URL",
    "http://loki.observability.svc.cluster.local:3100",
)
TEMPO_INTERNAL_URL = os.getenv(
    "TEMPO_INTERNAL_URL",
    "http://tempo.observability.svc.cluster.local:3100",
)

JENKINS_USER = os.getenv("JENKINS_USER", "admin")
JENKINS_PASSWORD = os.getenv("JENKINS_PASSWORD", "")

PLATFORM_NAMESPACES = ["jenkins-system", "argocd", "observability"]


def _external_url(sub: str) -> str:
    return f"{URL_SCHEME}://{sub}{HOST_SUFFIX}.{DOMAIN_NAME}"


def _k8s_load() -> bool:
    try:
        config.load_incluster_config()
        return True
    except Exception:
        try:
            config.load_kube_config()
            return True
        except Exception:
            return False


def _k8s_core() -> client.CoreV1Api | None:
    return client.CoreV1Api() if _k8s_load() else None


def _k8s_net() -> client.NetworkingV1Api | None:
    return client.NetworkingV1Api() if _k8s_load() else None


def _k8s_custom() -> client.CustomObjectsApi | None:
    return client.CustomObjectsApi() if _k8s_load() else None


def _jenkins_auth() -> tuple[str, str] | None:
    return (JENKINS_USER, JENKINS_PASSWORD) if JENKINS_PASSWORD else None


def check_platform_health() -> dict[str, Any]:
    """Probe all 4 core platform services + Loki/Tempo and return UP/DOWN + latency."""
    targets = [
        ("Jenkins", f"{JENKINS_INTERNAL_URL}/login", _external_url("jenkins")),
        ("Argo CD", f"{ARGOCD_INTERNAL_URL}/healthz", _external_url("argocd")),
        ("Grafana", f"{GRAFANA_INTERNAL_URL}/api/health", _external_url("grafana")),
        ("Prometheus", f"{PROMETHEUS_INTERNAL_URL}/-/healthy", _external_url("prometheus")),
        ("Loki", f"{LOKI_INTERNAL_URL}/ready", ""),
        ("Tempo", f"{TEMPO_INTERNAL_URL}/ready", ""),
    ]
    services = []
    with httpx.Client(timeout=4.0, follow_redirects=True) as http:
        for name, probe_url, external_url in targets:
            start = time.perf_counter()
            try:
                resp = http.get(probe_url)
                latency_ms = round((time.perf_counter() - start) * 1000, 1)
                is_up = 200 <= resp.status_code < 400
                services.append({
                    "name": name,
                    "status": "UP" if is_up else "DEGRADED",
                    "http_code": resp.status_code,
                    "latency_ms": latency_ms,
                    "url": external_url,
                })
            except Exception as exc:
                latency_ms = round((time.perf_counter() - start) * 1000, 1)
                services.append({
                    "name": name,
                    "status": "DOWN",
                    "http_code": 0,
                    "latency_ms": latency_ms,
                    "url": external_url,
                    "error": str(exc)[:120],
                })
    up_count = sum(1 for s in services if s["status"] == "UP")
    return {
        "environment": ENVIRONMENT_NAME,
        "up_count": up_count,
        "total_count": len(services),
        "services": services,
    }


WINDOW_SECONDS = {
    "15m": 15 * 60,
    "1h": 60 * 60,
    "6h": 6 * 60 * 60,
    "24h": 24 * 60 * 60,
    "7d": 7 * 24 * 60 * 60,
    "all": 0,
}


def list_jenkins_builds(window: str = "all") -> dict[str, Any]:
    """List Jenkins Org Scan repositories, branches, and build stats filtered by timeframe."""
    tree = (
        "jobs[name,jobs[name,jobs[name,color,"
        "builds[number,result,duration,timestamp,building]{0,20}]]]"
    )
    try:
        with httpx.Client(timeout=5.0, auth=_jenkins_auth()) as http:
            resp = http.get(f"{JENKINS_INTERNAL_URL}/api/json?tree={tree}")
            resp.raise_for_status()
            data = resp.json()
    except Exception as exc:
        return {"error": f"Unable to query Jenkins API: {exc}", "builds": [], "window": window}

    secs = WINDOW_SECONDS.get(window, 0)
    cutoff_ms = int((time.time() - secs) * 1000) if secs > 0 else 0

    builds = []
    for folder in data.get("jobs", []):
        folder_name = folder.get("name", "")
        for repo in folder.get("jobs", []):
            repo_name = repo.get("name", "")
            for branch in repo.get("jobs", []):
                branch_name = branch.get("name", "")
                raw_builds = branch.get("builds") or []
                for b in raw_builds:
                    ts = b.get("timestamp") or 0
                    if cutoff_ms and ts < cutoff_ms:
                        continue
                    builds.append({
                        "job": f"{folder_name}/{repo_name}/{branch_name}",
                        "repo": repo_name,
                        "branch": branch_name,
                        "build_number": b.get("number"),
                        "result": "RUNNING" if b.get("building") else (b.get("result") or "NOT_BUILT"),
                        "duration_s": round(b.get("duration", 0) / 1000, 1) if b.get("duration") else 0,
                        "timestamp_ms": ts,
                    })

    builds.sort(key=lambda x: x.get("timestamp_ms", 0), reverse=True)
    passed = sum(1 for b in builds if b["result"] == "SUCCESS")
    failed = sum(1 for b in builds if b["result"] in ("FAILURE", "UNSTABLE", "ABORTED"))
    durations = [b["duration_s"] for b in builds if b["duration_s"] > 0]
    avg_duration_s = round(sum(durations) / len(durations), 1) if durations else 0.0
    pass_rate = round((passed / len(builds)) * 100, 1) if builds else 100.0
    return {
        "window": window,
        "total_jobs": len(builds),
        "passed": passed,
        "failed": failed,
        "pass_rate_pct": pass_rate,
        "avg_duration_s": avg_duration_s,
        "builds": builds,
    }


def get_jenkins_build_log(repo: str, branch: str = "main", build_number: str = "lastBuild") -> str:
    """Fetch the last 80 lines of console output for a Jenkins pipeline build."""
    safe_repo = quote(str(repo), safe="")
    safe_branch = quote(str(branch), safe="")
    safe_build = quote(str(build_number), safe="")
    path = f"/job/github-org-scan/job/{safe_repo}/job/{safe_branch}/{safe_build}/consoleText"
    try:
        with httpx.Client(timeout=6.0, auth=_jenkins_auth()) as http:
            resp = http.get(f"{JENKINS_INTERNAL_URL}{path}")
            resp.raise_for_status()
            lines = resp.text.splitlines()
            return "\n".join(lines[-80:]) if lines else "(empty console log)"
    except Exception as exc:
        return f"Error fetching console log for {repo}/{branch}#{build_number}: {exc}"


def list_k8s_pods(namespace: str = "all") -> dict[str, Any]:
    """List Kubernetes pods, readiness, and restart counts across platform namespaces."""
    v1 = _k8s_core()
    if not v1:
        return {"error": "Kubernetes API unavailable", "pods": []}

    namespaces = PLATFORM_NAMESPACES if namespace == "all" else [namespace]
    pods_out = []
    for ns in namespaces:
        try:
            items = v1.list_namespaced_pod(ns).items
        except Exception as exc:
            pods_out.append({"namespace": ns, "name": "ERROR", "status": str(exc)[:100]})
            continue
        for pod in items:
            statuses = pod.status.container_statuses or []
            ready = sum(1 for c in statuses if c.ready)
            total = len(statuses)
            restarts = sum(c.restart_count for c in statuses)
            pods_out.append({
                "namespace": ns,
                "name": pod.metadata.name,
                "phase": pod.status.phase,
                "ready": f"{ready}/{total}",
                "restarts": restarts,
                "healthy": pod.status.phase == "Succeeded" or (pod.status.phase == "Running" and ready == total),
            })

    healthy = sum(1 for p in pods_out if p.get("healthy"))
    return {"healthy_pods": healthy, "total_pods": len(pods_out), "pods": pods_out}


_SIDECAR_MARKERS = ("config-reload", "-sc-", "sidecar", "reloader")


def _select_primary_container(pod_name: str, container_names: list[str]) -> str:
    """Pick the main application container when a pod has sidecars (e.g., grafana, loki, jenkins)."""
    non_sidecars = [c for c in container_names if not any(m in c for m in _SIDECAR_MARKERS)]
    candidates = non_sidecars or container_names
    for c in candidates:
        if c in pod_name:
            return c
    return candidates[0]


def get_k8s_pod_logs(
    namespace: str,
    pod_name: str,
    tail_lines: int = 60,
    container: str | None = None,
) -> str:
    """Fetch recent container logs for a specific Kubernetes pod (auto-selects primary container for multi-container pods)."""
    v1 = _k8s_core()
    if not v1:
        return "Kubernetes API unavailable."
    try:
        header = ""
        target_container = container
        if not target_container:
            pod = v1.read_namespaced_pod(name=pod_name, namespace=namespace)
            names = [c.name for c in (pod.spec.containers or [])]
            if len(names) > 1:
                target_container = _select_primary_container(pod_name, names)
                header = f"[container: {target_container} | available: {', '.join(names)}]\n\n"
            elif names:
                target_container = names[0]
        kwargs: dict[str, Any] = {
            "name": pod_name,
            "namespace": namespace,
            "tail_lines": min(tail_lines, 150),
        }
        if target_container:
            kwargs["container"] = target_container
        logs = v1.read_namespaced_pod_log(**kwargs)
        return f"{header}{logs}" if header else logs
    except Exception as exc:
        return f"Error reading logs for {namespace}/{pod_name}: {exc}"


def query_prometheus(promql: str) -> dict[str, Any]:
    """Execute a PromQL instant query against Prometheus."""
    try:
        with httpx.Client(timeout=5.0) as http:
            resp = http.get(f"{PROMETHEUS_INTERNAL_URL}/api/v1/query", params={"query": promql})
            resp.raise_for_status()
            payload = resp.json()
            results = payload.get("data", {}).get("result", [])[:15]
            return {"status": payload.get("status"), "results": results}
    except Exception as exc:
        return {"error": f"Prometheus query failed: {exc}", "results": []}


def query_loki_logs(logql: str = '{namespace="jenkins-system"}', limit: int = 25) -> dict[str, Any]:
    """Query recent logs from Loki using LogQL."""
    try:
        with httpx.Client(timeout=5.0) as http:
            resp = http.get(
                f"{LOKI_INTERNAL_URL}/loki/api/v1/query_range",
                params={"query": logql, "limit": min(limit, 50)},
            )
            resp.raise_for_status()
            streams = resp.json().get("data", {}).get("result", [])
            entries = []
            for stream in streams:
                labels = stream.get("stream", {})
                for ts, line in stream.get("values", []):
                    entries.append({
                        "pod": labels.get("pod", ""),
                        "namespace": labels.get("namespace", ""),
                        "line": line[:300],
                    })
            return {"count": len(entries), "entries": entries[:limit]}
    except Exception as exc:
        return {"error": f"Loki query failed: {exc}", "entries": []}


def search_tempo_traces(
    service_name: str = "jenkins-controller",
    limit: int = 10,
    window: str = "1h",
) -> dict[str, Any]:
    """Search recent distributed traces in Tempo within the selected timeframe."""
    try:
        with httpx.Client(timeout=5.0) as http:
            now = int(time.time())
            secs = WINDOW_SECONDS.get(window, 3600) or 24 * 3600
            params: dict[str, Any] = {
                "limit": min(limit, 20),
                "start": now - secs,
                "end": now,
            }
            if service_name:
                params["q"] = f'{{resource.service.name="{service_name}"}}'
            resp = http.get(f"{TEMPO_INTERNAL_URL}/api/search", params=params)
            resp.raise_for_status()
            traces = resp.json().get("traces", [])
            return {"count": len(traces), "window": window, "traces": traces}
    except Exception as exc:
        return {"error": f"Tempo search failed: {exc}", "traces": []}


def get_jenkins_queue() -> dict[str, Any]:
    """Inspect Jenkins build queue to see waiting/stuck jobs and blocking reasons."""
    try:
        with httpx.Client(timeout=5.0, auth=_jenkins_auth()) as http:
            resp = http.get(
                f"{JENKINS_INTERNAL_URL}/queue/api/json?tree=items[id,why,stuck,blocked,inQueueSince,task[name]]"
            )
            resp.raise_for_status()
            items = resp.json().get("items", [])
            return {
                "queued_count": len(items),
                "items": [
                    {
                        "id": i.get("id"),
                        "job": (i.get("task") or {}).get("name"),
                        "stuck": i.get("stuck", False),
                        "blocked": i.get("blocked", False),
                        "why": i.get("why", ""),
                    }
                    for i in items
                ],
            }
    except Exception as exc:
        return {"error": f"Unable to query Jenkins queue: {exc}", "items": []}


def list_jenkins_agents() -> dict[str, Any]:
    """List Jenkins controller/agent nodes, online/offline status, and executor counts."""
    try:
        with httpx.Client(timeout=5.0, auth=_jenkins_auth()) as http:
            resp = http.get(
                f"{JENKINS_INTERNAL_URL}/computer/api/json?tree=busyExecutors,totalExecutors,computer[displayName,offline,temporarilyOffline,offlineCauseReason,numExecutors]"
            )
            resp.raise_for_status()
            data = resp.json()
            return {
                "busy_executors": data.get("busyExecutors", 0),
                "total_executors": data.get("totalExecutors", 0),
                "nodes": data.get("computer", []),
            }
    except Exception as exc:
        return {"error": f"Unable to query Jenkins agents: {exc}", "nodes": []}


def list_jenkins_plugins() -> dict[str, Any]:
    """List installed Jenkins plugins, versions, and whether any are disabled or have updates."""
    try:
        with httpx.Client(timeout=6.0, auth=_jenkins_auth()) as http:
            resp = http.get(
                f"{JENKINS_INTERNAL_URL}/pluginManager/api/json?depth=1&tree=plugins[shortName,version,active,enabled,hasUpdate]"
            )
            resp.raise_for_status()
            plugins = resp.json().get("plugins", [])
            updates = [p["shortName"] for p in plugins if p.get("hasUpdate")]
            disabled = [p["shortName"] for p in plugins if not p.get("enabled")]
            return {
                "total_plugins": len(plugins),
                "updates_available": len(updates),
                "disabled_count": len(disabled),
                "disabled": disabled[:15],
                "plugins": [{"name": p["shortName"], "version": p["version"], "hasUpdate": p.get("hasUpdate", False)} for p in plugins[:30]],
            }
    except Exception as exc:
        return {"error": f"Unable to query Jenkins plugins: {exc}", "plugins": []}


def get_k8s_events(namespace: str = "all", warning_only: bool = True) -> dict[str, Any]:
    """Fetch recent Kubernetes events (OOMKilled, ImagePullBackOff, FailedScheduling, probe failures)."""
    v1 = _k8s_core()
    if not v1:
        return {"error": "Kubernetes API unavailable", "events": []}
    namespaces = PLATFORM_NAMESPACES if namespace == "all" else [namespace]
    events_out = []
    for ns in namespaces:
        try:
            items = v1.list_namespaced_event(ns).items
        except Exception:
            continue
        for ev in items:
            if warning_only and ev.type != "Warning":
                continue
            events_out.append({
                "namespace": ns,
                "type": ev.type,
                "reason": ev.reason,
                "object": f"{ev.involved_object.kind}/{ev.involved_object.name}",
                "count": ev.count or 1,
                "message": (ev.message or "")[:200],
            })
    return {"count": len(events_out), "events": events_out[-25:]}


def list_k8s_pvcs(namespace: str = "all") -> dict[str, Any]:
    """List PersistentVolumeClaims (status, capacity, StorageClass) across platform namespaces."""
    v1 = _k8s_core()
    if not v1:
        return {"error": "Kubernetes API unavailable", "pvcs": []}
    namespaces = PLATFORM_NAMESPACES if namespace == "all" else [namespace]
    pvcs = []
    for ns in namespaces:
        try:
            items = v1.list_namespaced_persistent_volume_claim(ns).items
        except Exception:
            continue
        for p in items:
            pvcs.append({
                "namespace": ns,
                "name": p.metadata.name,
                "phase": p.status.phase,
                "storage_class": p.spec.storage_class_name,
                "capacity": (p.status.capacity or {}).get("storage", "pending"),
            })
    return {"count": len(pvcs), "pvcs": pvcs}


def list_k8s_ingresses() -> dict[str, Any]:
    """List Kubernetes Ingress hosts, ingress classes, and backend services across platform namespaces."""
    net = _k8s_net()
    if not net:
        return {"error": "Kubernetes Networking API unavailable", "ingresses": []}
    out = []
    for ns in PLATFORM_NAMESPACES:
        try:
            items = net.list_namespaced_ingress(ns).items
        except Exception:
            continue
        for ing in items:
            hosts = [r.host for r in (ing.spec.rules or []) if r.host]
            out.append({
                "namespace": ns,
                "name": ing.metadata.name,
                "class": ing.spec.ingress_class_name,
                "hosts": hosts,
            })
    return {"count": len(out), "ingresses": out}


def list_argocd_apps() -> dict[str, Any]:
    """Read Argo CD Application CRDs (sync status, health status, pinned targetRevision)."""
    custom = _k8s_custom()
    if not custom:
        return {"error": "Kubernetes CustomObjects API unavailable", "apps": []}
    try:
        res = custom.list_namespaced_custom_object(
            group="argoproj.io", version="v1alpha1", namespace="argocd", plural="applications"
        )
        apps = []
        for item in res.get("items", []):
            status = item.get("status", {})
            spec = item.get("spec", {})
            sources = spec.get("sources") or ([spec["source"]] if spec.get("source") else [])
            revs = [f"{s.get('chart', s.get('repoURL', '')).split('/')[-1]}@{s.get('targetRevision', '')}" for s in sources]
            apps.append({
                "name": item.get("metadata", {}).get("name"),
                "sync_status": (status.get("sync") or {}).get("status", "Unknown"),
                "health_status": (status.get("health") or {}).get("status", "Unknown"),
                "sources": revs,
            })
        return {"count": len(apps), "apps": apps}
    except Exception as exc:
        return {"error": f"Unable to list Argo CD Applications: {exc}", "apps": []}


def list_grafana_status() -> dict[str, Any]:
    """Check Grafana API health, version, and database status."""
    try:
        with httpx.Client(timeout=4.0) as http:
            resp = http.get(f"{GRAFANA_INTERNAL_URL}/api/health")
            resp.raise_for_status()
            return resp.json()
    except Exception as exc:
        return {"error": f"Unable to query Grafana health: {exc}"}


def get_prometheus_alerts() -> dict[str, Any]:
    """Fetch active (firing / pending) PrometheusRule alerts from Prometheus."""
    try:
        with httpx.Client(timeout=3.0) as http:
            resp = http.get(f"{PROMETHEUS_INTERNAL_URL}/api/v1/alerts")
            resp.raise_for_status()
            raw = resp.json().get("data", {}).get("alerts", [])
        firing, pending = [], []
        for a in raw:
            labels = a.get("labels", {})
            annotations = a.get("annotations", {})
            name = labels.get("alertname", "UnknownAlert")
            severity = labels.get("severity", "info")
            # Always skip built-in Prometheus heartbeat/inhibitor rules; suppress Docker Desktop Kind noise locally only
            if name in ("Watchdog", "InfoInhibitor") or severity == "none":
                continue
            if ENVIRONMENT_NAME == "local-kind" and name in ("CPUThrottlingHigh", "NodeClockNotSynchronising"):
                continue
            entry = {
                "name": name,
                "severity": severity,
                "namespace": labels.get("namespace", "-"),
                "component": labels.get("component", labels.get("job", "-")),
                "state": a.get("state", "inactive"),
                "summary": annotations.get("summary") or annotations.get("description") or "",
                "active_at": a.get("activeAt", ""),
            }
            if entry["state"] == "firing":
                firing.append(entry)
            elif entry["state"] == "pending":
                pending.append(entry)
        return {
            "firing_count": len(firing),
            "pending_count": len(pending),
            "firing": firing,
            "pending": pending,
            "reachable": True,
        }
    except Exception as exc:
        return {
            "firing_count": 0,
            "pending_count": 0,
            "firing": [],
            "pending": [],
            "reachable": False,
            "error": str(exc),
        }


def _prom_scalar(promql: str) -> float | None:
    res = query_prometheus(promql)
    items = res.get("results") or []
    if not items:
        return None
    try:
        return round(float(items[0]["value"][1]), 1)
    except Exception:
        return None


def get_cluster_resources() -> dict[str, Any]:
    """Read cluster CPU/Memory utilization from Prometheus + FinOps cost estimate."""
    cpu_pct = _prom_scalar('100 - (avg(rate(node_cpu_seconds_total{mode="idle"}[5m])) * 100)')
    mem_pct = _prom_scalar('(1 - (sum(node_memory_MemAvailable_bytes) / sum(node_memory_MemTotal_bytes))) * 100')
    is_aws = ENVIRONMENT_NAME.startswith("aws")
    return {
        "cpu_pct": cpu_pct,
        "mem_pct": mem_pct,
        "finops_label": "~$0.24/hr (~$1 / 4h | ~$1.92 / 8h Spot Graviton)" if is_aws else "$0.00/hr (Local Kind)",
        "finops_mode": "aws-spot" if is_aws else "local-free",
    }


def get_dr_backup_status() -> dict[str, Any]:
    """Return Jenkins DR backup schedule & latest local archive metadata if mounted."""
    is_aws = ENVIRONMENT_NAME.startswith("aws")
    target = "AWS S3 (AES-256-CBC + SSE-S3)" if is_aws else "Local ./backups/ or AWS S3 (AES-256-CBC)"
    return {
        "schedule": "Daily 2:00 AM CST (GitHub Actions OIDC)",
        "restore_mode": "Manual workflow_dispatch (prod locked to main)",
        "encryption": "OpenSSL AES-256-CBC + PBKDF2 + SHA-256",
        "target": target,
        "workflow": ".github/workflows/jenkins-dr.yml",
    }
