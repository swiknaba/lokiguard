#!/bin/bash
set -e

#
# LokiGuard Mobile Router - Build Docker Image
# Cross-compiles for ARM64 on Mac, saves to build/image.tar
#

SCRIPT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
IMAGE_NAME="lokiguard-mobile-router"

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

mkdir -p "$SCRIPT_DIR/build"

# Build and export to local tarball
docker buildx build \
    --platform linux/arm64 \
    --build-arg GIT_SHA="$GIT_SHA" \
    --tag "$IMAGE_NAME:$GIT_SHA" \
    --tag "$IMAGE_NAME:latest" \
    --output type=docker,dest=../build/image.tar \
    .

IMAGE_SIZE=$(du -h "$SCRIPT_DIR/build/image.tar" | cut -f1)
log "Build complete!"
log "Image: $SCRIPT_DIR/build/image.tar ($IMAGE_SIZE)"
log ""
log "To deploy, run: ./scripts/deploy-mobile-router.sh"
