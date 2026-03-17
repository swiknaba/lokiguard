#!/bin/bash
set -e

#
# LokiGuard Mobile Router - Deploy to Raspberry Pi
# Transfers pre-built ARM64 image and starts the container
#

PI_HOST="${1:-lokiguard.local}"
PI_USER="admin"
SCRIPT_DIR="$(cd "$(dirname "$0")/.." && pwd)"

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

# Check if image exists
if [ ! -f "$SCRIPT_DIR/build/image.tar" ]; then
    warn "No built image found. Run build-mobile-router.sh first."
    exit 1
fi

log "Deploying LokiGuard Mobile Router to $PI_USER@$PI_HOST..."

# 1. Transfer image
IMAGE_SIZE=$(du -h "$SCRIPT_DIR/build/image.tar" | cut -f1)
log "Transferring image ($IMAGE_SIZE)..."
scp $SSH_OPTS "$SCRIPT_DIR/build/image.tar" "$PI_USER@$PI_HOST:~/lokiguard-image.tar"

# 2. Sync configuration files
log "Syncing configuration files..."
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

# 3. Load image and start container
log "Loading image and starting container..."
ssh $SSH_OPTS "$PI_USER@$PI_HOST" "bash -s" <<REMOTE_SCRIPT
set -e

# A. Install Docker if missing
if ! command -v docker &> /dev/null; then
    echo "[REMOTE] Docker not found. Running setup script..."
    chmod +x ~/lokiguard/scripts/setup_pi.sh
    sudo ~/lokiguard/scripts/setup_pi.sh
else
    echo "[REMOTE] Docker is already installed."
fi

# B. Load Image
if [ -f ~/lokiguard-image.tar ]; then
    echo "[REMOTE] Loading Docker image..."
    sudo docker load < ~/lokiguard-image.tar
    rm ~/lokiguard-image.tar
else
    echo "[REMOTE] Warning: No image tar found"
fi

# C. Start Container
echo "[REMOTE] Restarting Mobile Router..."
cd ~/lokiguard/mobile-router
sudo docker compose down || true
sudo docker compose up -d

echo "[REMOTE] Done!"
REMOTE_SCRIPT

log ""
log "Mobile Router deployed to $PI_HOST"
log "Dashboard: http://192.168.4.1:8080"
