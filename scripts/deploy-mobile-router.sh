#!/bin/bash
set -e

#
# LokiGuard Mobile Router - Deploy to Raspberry Pi
# Syncs pre-built image and config files to Pi
#

PI_HOST="${1:-lokiguard.local}"
PI_USER="admin"
SCRIPT_DIR="$(cd "$(dirname "$0")/.." && pwd)"

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'
log() { echo -e "${GREEN}[DEPLOY]${NC} $1"; }
warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }

# Check if image exists
if [ ! -f "$SCRIPT_DIR/build/image.tar" ]; then
    warn "No built image found. Run build-mobile-router.sh first."
    exit 1
fi

log "Deploying LokiGuard Mobile Router to $PI_USER@$PI_HOST..."

# 1. Transfer image
IMAGE_SIZE=$(du -h "$SCRIPT_DIR/build/image.tar" | cut -f1)
log "Transferring image ($IMAGE_SIZE)..."
scp "$SCRIPT_DIR/build/image.tar" "$PI_USER@$PI_HOST:~/lokiguard-image.tar"

# 2. Load image on Pi
log "Loading image on Pi..."
ssh "$PI_USER@$PI_HOST" "docker load < ~/lokiguard-image.tar && rm ~/lokiguard-image.tar"

# 3. Sync configuration files and scripts
log "Syncing configuration files..."
rsync -avz --progress \
    --exclude '.git' \
    --exclude 'build' \
    --exclude 'exit-node' \
    --exclude 'node_modules' \
    --exclude '__pycache__' \
    --exclude 'vendor' \
    --exclude '*.tar.gz' \
    --exclude '*.img.gz' \
    --exclude '.DS_Store' \
    "$SCRIPT_DIR/" "$PI_USER@$PI_HOST:~/lokiguard/"

log "Configuration synced!"

# 4. Restart container
log "Restarting container..."
ssh "$PI_USER@$PI_HOST" "cd ~/lokiguard/mobile-router && docker compose down && docker compose up -d"

log ""
log "Mobile Router deployed to $PI_HOST"
log "Dashboard: http://$PI_HOST:8080"
