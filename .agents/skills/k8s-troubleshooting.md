# Skill: Kubernetes Troubleshooting

> Reusable project instruction file (not an autonomous runtime).

- **Purpose**: Systematically diagnose pod scheduling, CrashLoopBackOff, PVC binding, RBAC, and networking issues in Kind or EKS.
- **Scope**: Workloads in `jenkins-system`, `argocd`, and `observability`.
- **Inputs**: Failing pod/service/PVC name, namespace, and target cluster context.
- **Expected Outputs**: Root cause identification, verified fix, and updated troubleshooting logs.
- **Rules**:
  - Always check resource pressure (`kubectl top nodes/pods`, events) first on a 16 GB Mac running Kind.
  - Never fix issues via ad-hoc `kubectl edit` without porting the change back into Git.
  - Record real issues immediately in `docs/troubleshooting/issues-faced.md` and `resolution-log.md`.
- **Validation Steps**:
  1. `kubectl get pods,pvc,events -n <ns> --sort-by='.lastTimestamp'`
  2. `kubectl describe pod <pod> -n <ns>`
  3. `kubectl logs <pod> -n <ns> --previous` (if restarting)
  4. Verify pod reaches `Running` and `Ready` (`1/1`) after Git-backed fix.
- **Documentation Responsibilities**: Log actual errors and verified fixes in `docs/troubleshooting/issues-faced.md` and `docs/troubleshooting/resolution-log.md`.
