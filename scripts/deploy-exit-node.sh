#!/bin/bash
set -e

#
# LokiGuard Exit Node - Deploy to Remote Server
# Builds images on the server and deploys the stack
# Uses wg.reinmiedl.com (DNS-only) since exit.example.com goes through Cloudflare proxy
#

EXIT_NODE_HOST="${1:-wg.reinmiedl.com}"
SSH_KEY="${SSH_KEY:-~/.ssh/lokiguard}"
SCRIPT_DIR="$(cd "$(dirname "$0")/.." && pwd)"

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'
log() { echo -e "${GREEN}[DEPLOY]${NC} $1"; }
warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }

GIT_SHA=$(git rev-parse --short HEAD 2>/dev/null || echo "unknown")
log "Deploying LokiGuard Exit Node to $EXIT_NODE_HOST..."
log "Version: $GIT_SHA"

# 1. Sync exit-node files to remote
log "Syncing files..."
rsync -avz --progress \
    -e "ssh -i $SSH_KEY -o StrictHostKeyChecking=no" \
    --exclude '.git' \
    --exclude 'node_modules' \
    --exclude '__pycache__' \
    --exclude '.DS_Store' \
    --exclude 'remote-deploy.sh' \
    "$SCRIPT_DIR/exit-node/" "root@$EXIT_NODE_HOST:/root/exit-node/"

# 2. Build and deploy on the server
log "Building and deploying on server..."
ssh -i "$SSH_KEY" -o StrictHostKeyChecking=no "root@$EXIT_NODE_HOST" bash -s <<REMOTE_SCRIPT
set -e
export GIT_SHA=$GIT_SHA
cd /root/exit-node

echo "[REMOTE] Stopping existing containers..."
docker-compose down || true

echo "[REMOTE] Building images..."
docker-compose build

echo "[REMOTE] Starting services..."
docker-compose up -d

echo "[REMOTE] Waiting for services to start..."
sleep 5

echo "[REMOTE] Service status:"
docker-compose ps
REMOTE_SCRIPT

# 3. Verify deployment
log "Verifying deployment..."
sleep 3
if curl -s --connect-timeout 5 "http://$EXIT_NODE_HOST:8080/healthz" > /dev/null 2>&1; then
    log "API is healthy!"
else
    warn "API health check failed - may still be starting"
fi

log ""
log "Exit Node deployed to $EXIT_NODE_HOST"
log "API: http://$EXIT_NODE_HOST:8080"
log "HTTPS: https://exit.example.com (via Cloudflare)"
log "WireGuard: $EXIT_NODE_HOST:51820/udp"
