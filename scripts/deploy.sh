#!/bin/bash
set -e

#
# LokiGuard - Deploy to Raspberry Pi
# Syncs code and optionally sets up the deploy key for git access
#

PI_HOST="${1:-lokiguard.local}"
PI_USER="admin"
REMOTE_DIR="/home/admin/lokiguard"

# 1Password configuration for deploy key
OP_ACCOUNT="my"
OP_ITEM_ID="kuuz2ihw4ihjann3eygh5dwwkm"
OP_MANUAL_URL="https://start.1password.com/open/i?a=PBBFARS6Q5EOXC5WXOS6TQFRMQ&v=oa7fc4gu5ka2mjpzceexnx3yoq&i=kuuz2ihw4ihjann3eygh5dwwkm&h=my.1password.com"

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

log() { echo -e "${GREEN}[DEPLOY]${NC} $1"; }
warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }

# Get script directory (project root)
SCRIPT_DIR="$(cd "$(dirname "$0")/.." && pwd)"

# 1. Sync files to Pi
log "Syncing LokiGuard to $PI_USER@$PI_HOST:$REMOTE_DIR..."

rsync -avz --progress \
    --exclude '.git' \
    --exclude '.env' \
    --exclude 'node_modules' \
    --exclude '__pycache__' \
    --exclude '*.tar.gz' \
    --exclude '*.img.gz' \
    "$SCRIPT_DIR/" "$PI_USER@$PI_HOST:$REMOTE_DIR/"

log "Code sync complete!"

# 2. Setup GitHub deploy key on Pi
log "Setting up GitHub deploy key..."

DEPLOY_KEY=""
if command -v op &> /dev/null; then
    log "Using 1Password CLI to fetch deploy key..."
    # Try to read the private key from 1Password
    # The field name for SSH keys is typically "private key"
    DEPLOY_KEY=$(op read "op://Private/$OP_ITEM_ID/private key" --account="$OP_ACCOUNT" 2>/dev/null) || true
    
    if [ -z "$DEPLOY_KEY" ]; then
        # Try alternate field name
        DEPLOY_KEY=$(op item get "$OP_ITEM_ID" --account="$OP_ACCOUNT" --fields label="private key" 2>/dev/null) || true
    fi
fi

if [ -n "$DEPLOY_KEY" ]; then
    log "Deploy key retrieved from 1Password"
    
    # Write key to temp file and scp to Pi
    TEMP_KEY=$(mktemp)
    echo "$DEPLOY_KEY" > "$TEMP_KEY"
    chmod 600 "$TEMP_KEY"
    
    # Copy to Pi
    ssh "$PI_USER@$PI_HOST" "mkdir -p ~/.ssh && chmod 700 ~/.ssh"
    scp "$TEMP_KEY" "$PI_USER@$PI_HOST:~/.ssh/lokiguard_deploy_key"
    ssh "$PI_USER@$PI_HOST" "chmod 600 ~/.ssh/lokiguard_deploy_key"
    
    # Configure SSH to use this key for GitHub
    ssh "$PI_USER@$PI_HOST" "cat >> ~/.ssh/config << 'EOF'
Host github.com
    HostName github.com
    User git
    IdentityFile ~/.ssh/lokiguard_deploy_key
    IdentitiesOnly yes
EOF"
    
    rm -f "$TEMP_KEY"
    log "Deploy key installed on Pi"
else
    warn "Could not retrieve deploy key from 1Password."
    warn "Please manually copy the deploy key to the Pi:"
    warn "  1. Get the key from: $OP_MANUAL_URL"
    warn "  2. Save it locally as: lokiguard_deploy_key"
    warn "  3. Run: scp lokiguard_deploy_key $PI_USER@$PI_HOST:~/.ssh/"
    warn "  4. Run: ssh $PI_USER@$PI_HOST 'chmod 600 ~/.ssh/lokiguard_deploy_key'"
fi

log ""
log "Deployment complete!"
log ""
log "Next steps on the Pi:"
log "  ssh $PI_USER@$PI_HOST"
log "  cd ~/lokiguard/mobile-router"
log "  docker compose up -d"
