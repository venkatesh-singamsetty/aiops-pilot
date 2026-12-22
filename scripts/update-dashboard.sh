#!/usr/bin/env bash
set -euo pipefail

# Updates the Live AWS Deployment Status table in docs/dashboard.md
# Usage: ./scripts/update-dashboard.sh <dev|prod> <deploy|rollback|destroy> [ref_or_tag]

ENV_NAME="${1:?Usage: update-dashboard.sh <dev|prod> <deploy|rollback|destroy> [ref]}"
ACTION="${2:?Usage: update-dashboard.sh <dev|prod> <deploy|rollback|destroy> [ref]}"
REF_LABEL="${3:-$(git rev-parse --short HEAD 2>/dev/null || echo '-')}"
TIMESTAMP_CST="$(TZ=America/Chicago date '+%Y-%m-%d %I:%M %p %Z')"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DASHBOARD="$ROOT_DIR/docs/dashboard.md"

python3 - "$DASHBOARD" "$ENV_NAME" "$ACTION" "$TIMESTAMP_CST" "$REF_LABEL" <<'PYEOF'
import pathlib, re, sys

dash_path, env_name, action, ts_cst, ref_label = sys.argv[1:]
p = pathlib.Path(dash_path)
text = p.read_text()

status = "⚪ DESTROYED (\\$0)" if action == "destroy" else "🟢 ACTIVE (~\\$0.24/hr)"
cluster = f"`aiopspilot-{env_name}-eks`"
new_row = f"| **`{env_name}`** | {status} | {cluster} | `{action}` | {ts_cst} | `{ref_label}` |"

pattern = rf"^\| \*\*`{re.escape(env_name)}`\*\* \|.*$"
updated, count = re.subn(pattern, new_row, text, flags=re.MULTILINE)
if count == 0:
    raise SystemExit(f"[ERROR] Could not find row for '{env_name}' in {dash_path}")

p.write_text(updated)
print(f"Updated docs/dashboard.md -> {env_name}: {status} ({action} @ {ts_cst})")
PYEOF
