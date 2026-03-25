#!/bin/bash
set -e

#
# LokiGuard Mobile Router — Deploy to Raspberry Pi
#
# Transfers a pre-built image and config to the Pi, then restarts the container.
# The image must already exist (run scripts/build-mobile-router.sh first).
#
# Usage:
#   ./scripts/deploy-mobile-router.sh               # full deploy (image + config + restart)
#   ./scripts/deploy-mobile-router.sh --config-only  # sync config/scripts + restart (no image)
#
# Set PI_HOST to override the default IP:
#   PI_HOST=172.20.10.5 ./scripts/deploy-mobile-router.sh
#

PI_HOST="${PI_HOST:-192.168.4.1}"
PI_USER="admin"
SCRIPT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
IMAGE_NAME="lokiguard-mobile-router"
IMAGE_TAR="$SCRIPT_DIR/build/image.tar"

# ── Flags ────────────────────────────────────────────────────────────────────
CONFIG_ONLY=false
for arg in "$@"; do
    if [ "$arg" = "--config-only" ]; then
        CONFIG_ONLY=true
    fi
done

# ── Helpers ──────────────────────────────────────────────────────────────────
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

log()  { echo -e "${GREEN}[DEPLOY]${NC} $1"; }
warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
err()  { echo -e "${RED}[ERROR]${NC} $1"; }
info() { echo -e "${CYAN}[INFO]${NC} $1"; }

# ── SSH ──────────────────────────────────────────────────────────────────────
SSH_KEY="${SSH_KEY:-$HOME/.ssh/lokiguard}"
SSH_KEY_OPT="-i $SSH_KEY"
SSH_OPTS="-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o GSSAPIAuthentication=no -o ServerAliveInterval=10 -o ConnectTimeout=30 $SSH_KEY_OPT"

remote() { ssh $SSH_OPTS "$PI_USER@$PI_HOST" "$@"; }

# ═════════════════════════════════════════════════════════════════════════════
# Step 1: Validate local image exists and confirm version with user
# ═════════════════════════════════════════════════════════════════════════════

if [ "$CONFIG_ONLY" = false ]; then
    if [ ! -f "$IMAGE_TAR" ]; then
        err "No image found at $IMAGE_TAR"
        err "Build first: ./scripts/build-mobile-router.sh"
        exit 1
    fi

    # Extract version from manifest.json (buildx OCI format), skip "latest" tag
    IMAGE_VERSION=$(tar -xf "$IMAGE_TAR" -O manifest.json 2>/dev/null \
        | sed 's/.*"RepoTags":\[//' | sed 's/\].*//' | tr -d '"' | tr ',' '\n' \
        | grep -v ':latest$' | sed 's/.*://' \
        || echo "(unknown)")

    IMAGE_SIZE=$(du -h "$IMAGE_TAR" | cut -f1)
    IMAGE_MODIFIED=$(date -r "$IMAGE_TAR" "+%Y-%m-%d %H:%M:%S")

    echo ""
    info "Image found: $IMAGE_TAR"
    info "Size:        $IMAGE_SIZE"
    info "Built:       $IMAGE_MODIFIED"
    info "Version:     $IMAGE_VERSION"
    echo ""

    read -rp "Deploy this image to $PI_USER@$PI_HOST? [y/N] " CONFIRM
    if [[ ! "$CONFIRM" =~ ^[Yy]$ ]]; then
        warn "Deploy aborted by user."
        exit 0
    fi
fi

# ═════════════════════════════════════════════════════════════════════════════
# Step 2: Validate remote host (SSH connectivity + Docker installed)
# ═════════════════════════════════════════════════════════════════════════════

log "Validating remote host $PI_HOST..."

if ! remote "true" 2>/dev/null; then
    err "Cannot reach $PI_USER@$PI_HOST via SSH."
    err "If Pi is on your home network, find its IP via your router's DHCP leases."
    exit 1
fi
log "SSH connection OK."

# Ensure Docker is installed on the Pi
DOCKER_INSTALLED=$(remote "command -v docker > /dev/null 2>&1 && echo yes || echo no")
if [ "$DOCKER_INSTALLED" = "no" ]; then
    warn "Docker not found on $PI_HOST. Running setup script..."
    remote "chmod +x ~/lokiguard/scripts/setup_pi.sh && sudo ~/lokiguard/scripts/setup_pi.sh"
fi
log "Docker OK."

# ═════════════════════════════════════════════════════════════════════════════
# Step 3: Transfer files
# ═════════════════════════════════════════════════════════════════════════════

# 3a. Transfer image tarball
if [ "$CONFIG_ONLY" = false ]; then
    log "Transferring image ($IMAGE_SIZE)..."
    scp $SSH_OPTS "$IMAGE_TAR" "$PI_USER@$PI_HOST:~/lokiguard-image.tar"
fi

# 3b. Sync configuration, scripts, and application code
log "Syncing project files..."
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

log "Setting permissions..."
remote "chmod +x ~/lokiguard/mobile-router/scripts/*.sh"

# ═════════════════════════════════════════════════════════════════════════════
# Step 4: Validate transfer integrity
# ═════════════════════════════════════════════════════════════════════════════

if [ "$CONFIG_ONLY" = false ]; then
    log "Validating image transfer..."

    LOCAL_SIZE=$(stat -f%z "$IMAGE_TAR")
    REMOTE_SIZE=$(remote "stat -c%s ~/lokiguard-image.tar")

    if [ "$LOCAL_SIZE" != "$REMOTE_SIZE" ]; then
        err "Image transfer verification failed!"
        err "Local:  $LOCAL_SIZE bytes"
        err "Remote: $REMOTE_SIZE bytes"
        exit 1
    fi
    log "Image transfer verified: ${LOCAL_SIZE} bytes."
fi

# ═════════════════════════════════════════════════════════════════════════════
# Step 5: Load image and restart container (detached — survives SSH disconnect)
# ═════════════════════════════════════════════════════════════════════════════

log "Triggering container restart on Pi (detached)..."

# Write a restart script to the Pi to avoid nested quoting issues,
# then run it via nohup so the deploy survives SSH disconnect.
remote "cat > /tmp/lokiguard-restart.sh << 'RESTART_EOF'
#!/bin/bash
set -e

if [ -f ~/lokiguard-image.tar ]; then
    echo '[REMOTE] Loading Docker image...'
    sudo docker load < ~/lokiguard-image.tar
    rm ~/lokiguard-image.tar
fi

echo '[REMOTE] Restarting Mobile Router...'
cd ~/lokiguard/mobile-router
sudo docker compose down || true
sudo docker compose up -d

echo '[REMOTE] Done.'
RESTART_EOF
chmod +x /tmp/lokiguard-restart.sh"

remote "nohup bash /tmp/lokiguard-restart.sh > /tmp/lokiguard-deploy.log 2>&1 &"

echo ""
log "Deploy initiated!"
log "Container restart is running in the background on the Pi."
log "Dashboard: http://lokiguard.local"
info "If deploying over the hotspot WiFi, reconnect in ~15 seconds."
info "Remote log: ssh $PI_USER@$PI_HOST cat /tmp/lokiguard-deploy.log"
