#!/bin/bash
set -e

#
# LokiGuard - Build Docker Image for Raspberry Pi
# Cross-compiles for ARM64 on Mac, then transfers to Pi via SCP
#

PI_HOST="${1:-lokiguard.local}"
PI_USER="admin"
IMAGE_NAME="lokiguard-mobile-router"
SCRIPT_DIR="$(cd "$(dirname "$0")/.." && pwd)"

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

log() { echo -e "${GREEN}[BUILD]${NC} $1"; }
warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }

# Get version tag
GIT_SHA=$(git rev-parse --short HEAD 2>/dev/null || echo "latest")

log "Building LokiGuard Mobile Router for ARM64 (Raspberry Pi)..."
log "Version: $GIT_SHA"

# Ensure buildx builder exists
if ! docker buildx inspect lokiguard-builder &>/dev/null; then
    log "Creating Docker buildx builder..."
    docker buildx create --name lokiguard-builder --use
else
    docker buildx use lokiguard-builder
fi

# Build for ARM64
log "Cross-compiling for linux/arm64..."
cd "$SCRIPT_DIR/mobile-router"

# Build and export to local tarball
docker buildx build \
    --platform linux/arm64 \
    --build-arg GIT_SHA="$GIT_SHA" \
    --tag "$IMAGE_NAME:$GIT_SHA" \
    --tag "$IMAGE_NAME:latest" \
    --output type=docker,dest=../build/image.tar \
    .

log "Build complete! Image saved to build/image.tar"

# Transfer to Pi
if [ -n "$PI_HOST" ] && [ "$PI_HOST" != "skip" ]; then
    log "Transferring image to $PI_USER@$PI_HOST..."
    
    IMAGE_SIZE=$(du -h "$SCRIPT_DIR/build/image.tar" | cut -f1)
    log "Image size: $IMAGE_SIZE"
    
    scp "$SCRIPT_DIR/build/image.tar" "$PI_USER@$PI_HOST:~/lokiguard-image.tar"
    
    log "Loading image on Pi..."
    ssh "$PI_USER@$PI_HOST" "docker load < ~/lokiguard-image.tar && rm ~/lokiguard-image.tar"
    
    log "Image loaded on Pi!"
    
    # Sync configuration files (docker-compose, .env.example, scripts)
    log "Syncing configuration files..."
    rsync -avz --progress \
        --exclude '.git' \
        --exclude 'node_modules' \
        --exclude '__pycache__' \
        --exclude 'vendor' \
        --exclude 'backend' \
        --exclude 'frontend' \
        --exclude '*.tar.gz' \
        --exclude '*.img.gz' \
        "$SCRIPT_DIR/mobile-router/" "$PI_USER@$PI_HOST:~/lokiguard/mobile-router/"
    
    log "Configuration synced!"
    
    # Restart container with new config
    log "Restarting container..."
    ssh "$PI_USER@$PI_HOST" "cd ~/lokiguard/mobile-router && docker compose down && docker compose up -d"
    
    log "Container restarted!"
fi

log ""
log "Mobile Router deployed to $PI_HOST"
log "Dashboard: http://$PI_HOST:8080"
