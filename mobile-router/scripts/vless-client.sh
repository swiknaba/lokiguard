#!/bin/bash
set -e

# VLESS+Reality client setup for Ghost Mode
# Connects directly to exit node (bypasses Cloudflare) using Xray-core

XRAY_CONFIG="/etc/lokiguard/xray/config.json"
XRAY_TEMPLATE="/etc/lokiguard/config/v2ray/xray-vless-client.json.template"
# Use the carefully constructed URL from switch-mode.sh
API_URL="${EXIT_NODE_API_URL}"

CURL_RESOLVE=""
if [ -f "/var/run/lokiguard/resolved-ip" ]; then
    RESOLVED_IP=$(cat "/var/run/lokiguard/resolved-ip")
    if [ -n "$RESOLVED_IP" ]; then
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

echo "=== LokiGuard Mobile Router: VLESS+Reality Client Setup ==="
mkdir -p $(dirname "$XRAY_CONFIG")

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

# Extract VLESS+Reality credentials from the vless sub-object
export VLESS_UUID=$(echo "$SERVER_INFO" | ruby -r json -e 'puts JSON.parse($stdin.read).dig("vless", "uuid") rescue ""')
export VLESS_REALITY_PUBLIC_KEY=$(echo "$SERVER_INFO" | ruby -r json -e 'puts JSON.parse($stdin.read).dig("vless", "public_key") rescue ""')
export VLESS_REALITY_SHORT_ID=$(echo "$SERVER_INFO" | ruby -r json -e 'puts JSON.parse($stdin.read).dig("vless", "short_id") rescue ""')
export VLESS_PORT=$(echo "$SERVER_INFO" | ruby -r json -e 'puts JSON.parse($stdin.read).dig("vless", "port") rescue "443"')

# SNI: use env override (from dashboard picker) or default
export VLESS_REALITY_SNI="${VLESS_REALITY_SNI:-web.whatsapp.com}"

# VLESS+Reality connects directly to the exit node (not through Cloudflare).
# Use the DNS-only hostname (WIREGUARD_IP) to avoid hitting Cloudflare's proxy.
WIREGUARD_SERVER_IP=$(echo "$SERVER_INFO" | ruby -r json -e 'puts JSON.parse($stdin.read).fetch("wireguard_ip") rescue ""')
DIRECT_HOST="${WIREGUARD_SERVER_IP:-$EXIT_NODE_IP}"

# Resolve to IPv4 (hotel WiFi often has broken IPv6)
RESOLVED_IPV4=$(getent hosts "$DIRECT_HOST" 2>/dev/null | awk '{print $1}' | grep '\.' | head -1)
if [ -n "$RESOLVED_IPV4" ] && [ "$RESOLVED_IPV4" != "$DIRECT_HOST" ]; then
    echo "Resolved VLESS endpoint: ${DIRECT_HOST} -> IPv4: ${RESOLVED_IPV4}"
    export EXIT_NODE_RESOLVED_IP="$RESOLVED_IPV4"
else
    export EXIT_NODE_RESOLVED_IP="$DIRECT_HOST"
fi

if [ -z "$VLESS_UUID" ]; then
    echo "Error: Failed to parse VLESS UUID from server info."
    echo "Response: $SERVER_INFO"
    exit 1
fi

if [ -z "$VLESS_REALITY_PUBLIC_KEY" ]; then
    echo "Error: VLESS Reality public key not available. Is xray-vless running on the exit node?"
    exit 1
fi

echo "UUID: ${VLESS_UUID}"
echo "SNI: ${VLESS_REALITY_SNI}"
echo "Server: ${EXIT_NODE_RESOLVED_IP}:${VLESS_PORT}"

# Save Node Name
NODE_NAME=$(echo "$SERVER_INFO" | ruby -r json -e 'puts JSON.parse($stdin.read)["name"] rescue "Unknown"')
NODE_LOCATION=$(echo "$SERVER_INFO" | ruby -r json -e 'puts JSON.parse($stdin.read)["location"] rescue "?"')
echo "${NODE_NAME} (${NODE_LOCATION})" > /var/run/lokiguard/current-node
echo "Connected to: ${NODE_NAME} (${NODE_LOCATION})"

# Generate Xray config
echo "Generating Xray VLESS+Reality config..."
envsubst < "${XRAY_TEMPLATE}" > "${XRAY_CONFIG}"

# Start Xray (kill any existing v2ray/xray processes first)
if pgrep xray > /dev/null; then
    echo "Restarting Xray..."
    killall xray || true
    sleep 1
fi
if pgrep v2ray > /dev/null; then
    echo "Stopping V2Ray (switching to Xray)..."
    killall v2ray || true
    sleep 1
fi

echo "Starting Xray process..."
xray run -config "${XRAY_CONFIG}" &

echo "VLESS+Reality client started (Ghost Mode)."
