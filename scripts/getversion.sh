#!/bin/bash
#
# Generates a consistent version string for LokiGuard.
# Format: "${latest_tag}-${short_hash}", e.g. "v0.1.0-a63c10d"
# Falls back to "unknown-${short_hash}" if no tags exist.
#
# Usage:
#   ./scripts/getversion.sh          # prints version to stdout
#   VERSION=$(./scripts/getversion.sh)
#

TAG=$(git describe --tags --abbrev=0 2>/dev/null || echo "unknown")
HASH=$(git rev-parse --short HEAD 2>/dev/null || echo "unknown")
# Mark builds of uncommitted changes, so that a deploy check can tell them apart from HEAD.
git diff --quiet HEAD 2>/dev/null || HASH="${HASH}-dirty"

echo "${TAG}-${HASH}"
