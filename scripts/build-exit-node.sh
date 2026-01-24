#!/bin/bash
set -e

#
# LokiGuard Exit Node - Build and Start
# Builds containers with current git SHA for version tracking
#

SCRIPT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$SCRIPT_DIR/exit-node"

# Get current git SHA
export GIT_SHA=$(git rev-parse --short HEAD 2>/dev/null || echo "dev")

echo "[BUILD] Building LokiGuard Exit Node..."
echo "[BUILD] Version: $GIT_SHA"

# Build and start
docker compose up -d --build "$@"

echo "[BUILD] Exit node started!"
echo "[BUILD] API: http://localhost:8080"
echo "[BUILD] WireGuard: UDP 51820"
