#!/bin/bash
set -e

#
# LokiGuard Exit Node - Build Docker Images
# Builds containers locally with current git SHA for version tracking
#

SCRIPT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$SCRIPT_DIR/exit-node"

GREEN='\033[0;32m'
NC='\033[0m'
log() { echo -e "${GREEN}[BUILD]${NC} $1"; }

# Get current git SHA
export GIT_SHA=$(git rev-parse --short HEAD 2>/dev/null || echo "dev")

log "Building LokiGuard Exit Node..."
log "Version: $GIT_SHA"

# Build images
docker compose build --build-arg GIT_SHA=$GIT_SHA "$@"

# Tag images as latest
log "Tagging images as latest..."
docker tag lokiguard/exit-node-nginx:$GIT_SHA lokiguard/exit-node-nginx:latest
docker tag lokiguard/exit-node-api:$GIT_SHA lokiguard/exit-node-api:latest
docker tag lokiguard/exit-node-bastion:$GIT_SHA lokiguard/exit-node-bastion:latest
docker tag lokiguard/exit-node-wireguard:$GIT_SHA lokiguard/exit-node-wireguard:latest
docker tag lokiguard/exit-node-v2ray:$GIT_SHA lokiguard/exit-node-v2ray:latest

log "Build complete!"
log "Images built:"
docker images | grep lokiguard/exit-node | head -5

log ""
log "To run locally:"
log "  cd exit-node && docker compose up"
