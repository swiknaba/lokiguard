#!/bin/bash
#
# Tail logs from the LokiGuard Mobile Router on the Raspberry Pi
#

PI_HOST="${1:-lokiguard.local}"
PI_USER="admin"
LINES="${2:-50}"

echo "🔍 Tailing logs from $PI_USER@$PI_HOST (last $LINES lines, then follow)..."
echo "   Press Ctrl+C to stop"
echo ""

ssh "$PI_USER@$PI_HOST" "docker logs lokiguard-router --tail $LINES -f"
