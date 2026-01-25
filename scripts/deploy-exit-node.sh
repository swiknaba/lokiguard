#!/bin/bash
set -e

#
# LokiGuard Exit Node - Deploy to Remote Server
# Deploys exit-node stack to exit.example.com
#

EXIT_NODE_HOST="${1:-exit.example.com}"
SSH_KEY="${SSH_KEY:-~/.ssh/lokiguard}"
SCRIPT_DIR="$(cd "$(dirname "$0")/.." && pwd)"

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'
log() { echo -e "${GREEN}[DEPLOY]${NC} $1"; }
warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }

# Get current git SHA
export GIT_SHA=$(git rev-parse --short HEAD 2>/dev/null || echo "dev")

log "Deploying LokiGuard Exit Node to $EXIT_NODE_HOST..."
log "Version: $GIT_SHA"

# 1. Sync exit-node files to remote
log "Syncing files..."
scp -i "$SSH_KEY" -r "$SCRIPT_DIR/exit-node" "root@$EXIT_NODE_HOST:/root/"

# 2. Build and restart containers on remote (using docker-compose v1 syntax for Ubuntu compatibility)
log "Building and starting containers on remote..."
ssh -i "$SSH_KEY" "root@$EXIT_NODE_HOST" "cd /root/exit-node && export GIT_SHA=$GIT_SHA && docker-compose down && docker-compose build --build-arg GIT_SHA=$GIT_SHA --no-cache && docker-compose up -d 2>&1" | tail -30

# 3. Verify deployment
log "Verifying deployment..."
sleep 5
if curl -s --connect-timeout 5 "http://$EXIT_NODE_HOST:8080/healthz" > /dev/null; then
    log "API is healthy!"
else
    warn "API health check failed - may still be starting"
fi

log ""
log "Exit Node deployed to $EXIT_NODE_HOST"
log "API: http://$EXIT_NODE_HOST:8080"
log "WireGuard: UDP 51820"
