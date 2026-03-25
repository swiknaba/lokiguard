#!/bin/bash
set -e

#
# LokiGuard Mobile Router - Build Docker Image
# Cross-compiles for ARM64 on Mac, saves to build/image.tar
#
# Usage:
#   ./scripts/build-mobile-router.sh           # incremental build
#   ./scripts/build-mobile-router.sh --fresh   # no-cache build (use after config changes)
#

SCRIPT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
IMAGE_NAME="lokiguard-mobile-router"

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'
log() { echo -e "${GREEN}[BUILD]${NC} $1"; }
warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }

# Get version tag
GIT_SHA=$("$SCRIPT_DIR/scripts/getversion.sh")

# Check for --fresh flag
EXTRA_ARGS=""
if [ "$1" = "--fresh" ]; then
    EXTRA_ARGS="--no-cache"
    log "Fresh build requested (no cache)"
fi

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
# GIT_SHA as build arg also busts cache for the final COPY layers
docker buildx build \
    --platform linux/arm64 \
    --build-arg GIT_SHA="$GIT_SHA" \
    --tag "$IMAGE_NAME:latest" \
    --tag "$IMAGE_NAME:$GIT_SHA" \
    --output type=docker,dest=../build/image.tar \
    $EXTRA_ARGS \
    .

IMAGE_SIZE=$(du -h "$SCRIPT_DIR/build/image.tar" | cut -f1)
log "Build complete!"
log "Image: $SCRIPT_DIR/build/image.tar ($IMAGE_SIZE)"
log ""
log "To deploy, run: ./scripts/deploy-mobile-router.sh"
