#!/usr/bin/env bash
set -euo pipefail

CLUSTER_NAME="jenkinspilot-local"

if kind get clusters 2>/dev/null | grep -qx "$CLUSTER_NAME"; then
  echo "Deleting Kind cluster '$CLUSTER_NAME' to reclaim Mac RAM..."
  kind delete cluster --name "$CLUSTER_NAME"
  echo "Cluster '$CLUSTER_NAME' deleted."
else
  echo "Kind cluster '$CLUSTER_NAME' does not exist."
fi
