#!/bin/bash
set -e

#
# LokiGuard Exit Node - Build Docker Images locally
# Images are built on the server during deploy, this is for local testing only
#

SCRIPT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$SCRIPT_DIR/exit-node"

GREEN='\033[0;32m'
NC='\033[0m'
log() { echo -e "${GREEN}[BUILD]${NC} $1"; }

log "Building LokiGuard Exit Node..."

# Build images
docker compose build "$@"

log "Build complete!"
log "Images built:"
docker images | grep lokiguard/exit-node | head -10

log ""
log "To run locally:"
log "  cd exit-node && docker compose up"
