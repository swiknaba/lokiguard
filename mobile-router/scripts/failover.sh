#!/bin/bash
# failover.sh

CURRENT_NODE_FILE="/var/run/lokiguard/current-node-url"
CURRENT_MODE_FILE="/var/run/lokiguard/current-mode"

echo "=== Failover Initiated ==="

# Get Next Node using Ruby
NEXT_NODE_URL=$(ruby -e "
    urls = ENV['EXIT_NODES'].to_s.split(',').map(&:strip).reject(&:empty?)
    if urls.empty?
      puts ''
      exit
    end
    
    node_file = '$CURRENT_NODE_FILE'
    current = File.read(node_file).strip rescue ''
    
    if current.empty?
      puts urls.first
    else
      idx = urls.index(current)
      if idx
        # Rotate to next, wrap around
        puts urls[(idx + 1) % urls.length]
      else
        # Current not found in list (config changed?), start at first
        puts urls.first
      end
    end
")

if [ -z "$NEXT_NODE_URL" ]; then
    echo "No exit nodes configured. Running in standalone mode (no VPN)."
    echo "Dashboard is accessible, but traffic is NOT tunneled."
    exit 0  # Exit gracefully, don't crash
fi

echo "Switching to next node: ${NEXT_NODE_URL}"
echo "${NEXT_NODE_URL}" > "${CURRENT_NODE_FILE}"

# Trigger Mode Switch to Apply Changes
# IMPORTANT: Check current mode first. If explicitly set to 'off', skip VPN entirely.
# Use fallback to DEFAULT_MODE only if CURRENT_MODE is explicitly none/empty
MODE=$(cat "${CURRENT_MODE_FILE}" 2>/dev/null || echo "${DEFAULT_MODE:-fast}")

echo "DEBUG: failover.sh execution. MODE='${MODE}'"
if [ "${MODE}" = "off" ] || [ "${MODE}" = "none" ]; then
    echo "Current mode is '${MODE}'. VPN will not start automatically."
    echo "off" > "${CURRENT_MODE_FILE}"
    exit 0
fi

# Otherwise, use saved mode or fallback to DEFAULT_MODE
MODE=$(cat "${CURRENT_MODE_FILE}" 2>/dev/null || echo "${DEFAULT_MODE:-fast}")
export EXIT_NODE_API_URL="${NEXT_NODE_URL}"

# We invoke switch-mode.sh. 
# NOTE: switch-mode.sh needs to pick up the new URL.
# Since switch-mode.sh calls client scripts (wireguard-client.sh),
# we need to ensure those client scripts read from the file or env var.
# I will modify client scripts to read from CURRENT_NODE_FILE if it exists.

/opt/lokiguard/scripts/switch-mode.sh "${MODE}"
