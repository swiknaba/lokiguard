#!/bin/bash
set -e

#
# LokiGuard Mobile Router - Deploy to Raspberry Pi
#
# Builds the image (if not already built), transfers it to the Pi, syncs
# config/scripts, and restarts. This is the standard deploy flow.
#
# Usage:
#   ./scripts/deploy-mobile-router.sh [PI_IP]               # full deploy (build + transfer + restart)
#   ./scripts/deploy-mobile-router.sh [PI_IP] --config-only  # sync scripts/config + restart (no image)
#
# Finding the Pi's IP:
#   The Pi creates its own WiFi hotspot at 192.168.4.1, but you deploy via
#   the Pi's upstream WiFi interface. To find the right IP:
#     1. Check your home router's DHCP leases for "lokiguard"
#     2. Or SSH into the Pi via hotspot first: ssh admin@192.168.4.1
#        then run: ip addr show wlan0 | grep inet
#

PI_HOST="${1:-192.168.4.1}"
PI_USER="admin"
SCRIPT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
CONFIG_ONLY=false

# Check for --config-only flag
for arg in "$@"; do
    if [ "$arg" = "--config-only" ]; then
        CONFIG_ONLY=true
    fi
done

# SSH Options
SSH_KEY_OPT=""
if [ -n "$SSH_KEY" ]; then
    SSH_KEY_OPT="-i $SSH_KEY"
fi
SSH_OPTS="-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null $SSH_KEY_OPT"

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'
log() { echo -e "${GREEN}[DEPLOY]${NC} $1"; }
warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }

log "Deploying LokiGuard Mobile Router to $PI_USER@$PI_HOST..."

# 1. Build image if needed (skip for --config-only)
if [ "$CONFIG_ONLY" = false ]; then
    if [ ! -f "$SCRIPT_DIR/build/image.tar" ]; then
        log "No image found. Building..."
        "$SCRIPT_DIR/scripts/build-mobile-router.sh"
    fi

    IMAGE_SIZE=$(du -h "$SCRIPT_DIR/build/image.tar" | cut -f1)
    log "Transferring image ($IMAGE_SIZE)..."
    scp $SSH_OPTS "$SCRIPT_DIR/build/image.tar" "$PI_USER@$PI_HOST:~/lokiguard-image.tar"
else
    log "Config-only mode (skipping image transfer)"
fi

# 2. Sync configuration files and scripts
log "Syncing files..."
rsync -avz --progress -e "ssh $SSH_OPTS" \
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

# 3. Ensure scripts are executable
log "Setting permissions..."
ssh $SSH_OPTS "$PI_USER@$PI_HOST" "chmod +x ~/lokiguard/mobile-router/scripts/*.sh"

# 4. Load image and restart container
log "Restarting container..."
ssh $SSH_OPTS "$PI_USER@$PI_HOST" "bash -s" <<REMOTE_SCRIPT
set -e

# A. Install Docker if missing
if ! command -v docker &> /dev/null; then
    echo "[REMOTE] Docker not found. Running setup script..."
    chmod +x ~/lokiguard/scripts/setup_pi.sh
    sudo ~/lokiguard/scripts/setup_pi.sh
fi

# B. Load image if transferred
if [ -f ~/lokiguard-image.tar ]; then
    echo "[REMOTE] Loading Docker image..."
    sudo docker load < ~/lokiguard-image.tar
    rm ~/lokiguard-image.tar
fi

# C. Restart container
echo "[REMOTE] Restarting Mobile Router..."
cd ~/lokiguard/mobile-router
sudo docker compose down || true
sudo docker compose up -d

echo "[REMOTE] Done!"
REMOTE_SCRIPT

log ""
log "Mobile Router deployed to $PI_HOST"
log "Dashboard: http://192.168.4.1:8080"
