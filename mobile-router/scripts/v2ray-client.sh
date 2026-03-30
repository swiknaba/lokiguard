#!/bin/bash
set -e

# Configuration
V2RAY_CONFIG="/etc/lokiguard/v2ray/config.json"
V2RAY_TEMPLATE="/etc/lokiguard/config/v2ray/client.json.template"
# Use the carefully constructed URL from switch-mode.sh
API_URL="${EXIT_NODE_API_URL}"

CURL_RESOLVE=""
if [ -f "/var/run/lokiguard/resolved-ip" ]; then
    RESOLVED_IP=$(cat "/var/run/lokiguard/resolved-ip")
    if [ -n "$RESOLVED_IP" ]; then
        # Parse hostname and port from API_URL (e.g., https://exit.example.com:443)
        # Using bash parameter expansion or simple sed/cut
        HOST_PORT=$(echo "$API_URL" | sed -E 's|^https?://||' | cut -d/ -f1)
        HOSTNAME=$(echo "$HOST_PORT" | cut -d: -f1)
        PORT=$(echo "$HOST_PORT" | cut -s -d: -f2)
        if [ -z "$PORT" ]; then
            if echo "$API_URL" | grep -q "^https://"; then
                PORT="443"
            else
                PORT="80"
            fi
        fi
        
        if [ -n "$HOSTNAME" ]; then
            CURL_RESOLVE="--resolve ${HOSTNAME}:${PORT}:${RESOLVED_IP}"
        fi
    fi
fi

MAX_RETRIES=30

echo "=== LokiGuard Mobile Router: V2Ray Client Setup ==="
mkdir -p $(dirname "$V2RAY_CONFIG")

# 1. Fetch Server Info (UUID, etc.) from Exit Node API
# We need to implement /node-info fully in the exit node first? 
# Issue 004 implemented /node-info but it might not return UUID/Path yet.
# Assuming /node-info returns JSON with relevant details.

echo "Fetching exit node info from ${API_URL}..."

fetch_server_info() {
    curl -s --fail --connect-timeout 5 --max-time 15 $CURL_RESOLVE "${API_URL}/api/node-info"
}

SERVER_INFO=""
RETRY_COUNT=0

while [ -z "$SERVER_INFO" ]; do
    SERVER_INFO=$(fetch_server_info || true)
    if [ -n "$SERVER_INFO" ]; then break; fi
    RETRY_COUNT=$((RETRY_COUNT + 1))
    if [ "$RETRY_COUNT" -ge "$MAX_RETRIES" ]; then
        echo "Error: Could not fetch server info."
        exit 1
    fi
    sleep 2
done

# Extract variables using ruby (since jq is not guaranteed)
export V2RAY_UUID=$(echo "$SERVER_INFO" | ruby -r json -e 'puts JSON.parse($stdin.read).fetch("uuid") rescue ""')
export WS_PATH=$(echo "$SERVER_INFO" | ruby -r json -e 'puts JSON.parse($stdin.read).fetch("ws_path") rescue ""')
export TLS_PORT=$(echo "$SERVER_INFO" | ruby -r json -e 'puts JSON.parse($stdin.read).fetch("tls_port") rescue "443"')
export UDP_PORT=$(echo "$SERVER_INFO" | ruby -r json -e 'puts JSON.parse($stdin.read).fetch("mkcp_port") rescue "8443"')
export EXIT_NODE_IP=$(echo "$SERVER_INFO" | ruby -r json -e 'puts JSON.parse($stdin.read).fetch("ip") rescue "'$WIREGUARD_SERVER_IP'"')

# Resolve the V2Ray domain to an IPv4 address now (while DNS is still open via bootstrap).
# Hotel/captive-portal WiFi rarely has working IPv6 routes, so we force IPv4.
RESOLVED_IPV4=$(getent hosts "$EXIT_NODE_IP" 2>/dev/null | awk '{print $1}' | grep '\.' | head -1)
if [ -n "$RESOLVED_IPV4" ] && [ "$RESOLVED_IPV4" != "$EXIT_NODE_IP" ]; then
    echo "Resolved V2Ray endpoint: ${EXIT_NODE_IP} -> IPv4: ${RESOLVED_IPV4}"
    export EXIT_NODE_RESOLVED_IP="$RESOLVED_IPV4"
else
    # EXIT_NODE_IP is already an IP address, or resolution failed
    export EXIT_NODE_RESOLVED_IP="$EXIT_NODE_IP"
fi

if [ -z "$V2RAY_UUID" ]; then
    echo "Error: Failed to parse V2Ray UUID from server info."
    echo "Response: $SERVER_INFO"
    exit 1
fi

echo "UUID: ${V2RAY_UUID}"
echo "WS Path: ${WS_PATH}"

# Save Node Name
NODE_NAME=$(echo "$SERVER_INFO" | ruby -r json -e 'puts JSON.parse($stdin.read)["name"] rescue "Unknown"')
NODE_LOCATION=$(echo "$SERVER_INFO" | ruby -r json -e 'puts JSON.parse($stdin.read)["location"] rescue "?"')
echo "${NODE_NAME} (${NODE_LOCATION})" > /var/run/lokiguard/current-node
echo "Connected to: ${NODE_NAME} (${NODE_LOCATION})"

# 2. Generate Configuration
echo "Generating V2Ray config..."
envsubst < "${V2RAY_TEMPLATE}" > "${V2RAY_CONFIG}"

# 3. Start V2Ray
# If running in monolithic container, we might need to run it in background or as a service.
# For now, let's assume we start it here or restart it.
if pgrep v2ray > /dev/null; then
    echo "Restarting V2Ray..."
    killall v2ray || true
    sleep 1
fi

# Starting v2ray in background? Or is this script called by switch-mode.sh and expected to return?
# V2Ray should run in background.
echo "Starting V2Ray process..."
v2ray run -config "${V2RAY_CONFIG}" &

echo "V2Ray client started."
