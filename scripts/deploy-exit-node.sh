#!/bin/bash
set -euo pipefail

#
# LokiGuard Exit Node - Deploy to Remote Server
# Syncs exit-node/, rebuilds and restarts the stack on the server, and waits until every service is healthy.
# Then scripts/verify-exit-node.sh sends traffic through every subscription link from this machine.
#
# Settings: EXIT_NODE_SSH_HOST and EXIT_NODE_API_HOST, from the environment or scripts/.env.
#

SCRIPT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
ENV_FILE="$SCRIPT_DIR/scripts/.env"
# Read single keys only: scripts/.env also holds values that are not valid shell.
setting() { [ -f "$ENV_FILE" ] && sed -n "s/^$1=//p" "$ENV_FILE" | tail -1; }
EXIT_NODE_SSH_HOST="${EXIT_NODE_SSH_HOST:-$(setting EXIT_NODE_SSH_HOST)}"
EXIT_NODE_API_HOST="${EXIT_NODE_API_HOST:-$(setting EXIT_NODE_API_HOST)}"
SSH_KEY="${SSH_KEY:-$HOME/.ssh/lokiguard}"
: "${EXIT_NODE_SSH_HOST:?Set EXIT_NODE_SSH_HOST in scripts/.env}"
: "${EXIT_NODE_API_HOST:?Set EXIT_NODE_API_HOST in scripts/.env}"

GREEN='\033[0;32m'
NC='\033[0m'
log() { echo -e "${GREEN}[DEPLOY]${NC} $1"; }

# Fail before the server changes if this machine cannot run the verification.
"$SCRIPT_DIR/scripts/verify-exit-node.sh" --prepare

GIT_SHA=$("$SCRIPT_DIR/scripts/getversion.sh")
SSH=(ssh -i "$SSH_KEY" -o StrictHostKeyChecking=accept-new)
log "Deploying LokiGuard Exit Node $GIT_SHA to $EXIT_NODE_SSH_HOST..."

"${SSH[@]}" "root@$EXIT_NODE_SSH_HOST" "mkdir -p /root/apps/lokiguard"

log "Backing up the current deployment..."
"${SSH[@]}" "root@$EXIT_NODE_SSH_HOST" bash -s <<'REMOTE_SCRIPT'
set -euo pipefail
cd /root/apps/lokiguard
# Rollback: copy docker-compose.yml and .env back from the backup, then run docker compose up -d.
# The volume archives contain keys. The backup directory is root-only.
backup="rollout-$(date -u +%Y%m%dT%H%M%SZ)"
install -d -m 700 "$backup"
cp -p docker-compose.yml .env "$backup/"
docker compose ps --format '{{.Service}} {{.Image}}' > "$backup/images.txt"
for volume in $(docker volume ls -q --filter label=com.docker.compose.project=lokiguard); do
    docker run --rm -v "$volume:/volume:ro" -v "$PWD/$backup:/backup" alpine:3.23.7 \
        tar -czf "/backup/$volume.tgz" -C /volume .
done
echo "[REMOTE] Backup: /root/apps/lokiguard/$backup"
REMOTE_SCRIPT

log "Syncing files..."
rsync -az \
    -e "ssh -i $SSH_KEY -o StrictHostKeyChecking=accept-new" \
    --exclude '.git' \
    --exclude '.env' \
    --exclude '.DS_Store' \
    --exclude 'remote-deploy.sh' \
    "$SCRIPT_DIR/exit-node/" "root@$EXIT_NODE_SSH_HOST:/root/apps/lokiguard/"

log "Building and starting services..."
"${SSH[@]}" "root@$EXIT_NODE_SSH_HOST" bash -s <<REMOTE_SCRIPT
set -euo pipefail
cd /root/apps/lokiguard
# Pin the deployed images, so that a later plain "docker compose up" does not look for "latest".
sed -i '/^GIT_SHA=/d' .env
echo "GIT_SHA=$GIT_SHA" >> .env
docker compose up -d --build --remove-orphans --wait --wait-timeout 300
docker compose ps
REMOTE_SCRIPT

log "Verifying from this machine..."
"$SCRIPT_DIR/scripts/verify-exit-node.sh" "$EXIT_NODE_API_HOST" "$GIT_SHA"
log "Exit node $GIT_SHA is deployed and verified."
