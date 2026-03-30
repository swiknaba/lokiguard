#!/bin/bash
set -e

# Configuration
WG_CONFIG="/etc/wireguard/wg0.conf"
WG_TEMPLATE="/etc/wireguard/wg-fast.conf.template"
KEY_DIR="/data/wireguard"
# Use the carefully constructed URL from switch-mode.sh
API_URL="${EXIT_NODE_API_URL}"

CURL_RESOLVE=""
if [ -f "/var/run/lokiguard/resolved-ip" ]; then
    RESOLVED_IP=$(cat "/var/run/lokiguard/resolved-ip")
    if [ -n "$RESOLVED_IP" ]; then
        # Parse hostname and port from API_URL (e.g., https://exit.example.com:443)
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

MAX_RETRIES=10

echo "=== LokiGuard Mobile Router: WireGuard Client Setup ==="

mkdir -p "${KEY_DIR}"

# 1. Generate Client Keys
if [ ! -f "${KEY_DIR}/privatekey" ]; then
    echo "Generating client keys..."
    wg genkey | tee "${KEY_DIR}/privatekey" | wg pubkey > "${KEY_DIR}/publickey"
    chmod 600 "${KEY_DIR}/privatekey"
fi

CLIENT_PRIVATE_KEY=$(cat "${KEY_DIR}/privatekey")
CLIENT_PUBLIC_KEY=$(cat "${KEY_DIR}/publickey")

echo "Client Public Key: ${CLIENT_PUBLIC_KEY}"

# 2. Fetch Server Info from Exit Node API
echo "Fetching exit node info from ${API_URL}..."

fetch_server_key() {
    curl -s --fail --connect-timeout 5 --max-time 15 $CURL_RESOLVE "${API_URL}/api/public-key"
}

SERVER_INFO=""
RETRY_COUNT=0

while [ -z "$SERVER_INFO" ]; do
    SERVER_INFO=$(fetch_server_key || true)
    
    if [ -n "$SERVER_INFO" ]; then
        break
    fi
    
    RETRY_COUNT=$((RETRY_COUNT + 1))
    if [ "$RETRY_COUNT" -ge "$MAX_RETRIES" ]; then
        echo "Error: Could not fetch server key after ${MAX_RETRIES} attempts. Giving up."
        exit 1
    fi
    
    echo "Waiting for exit node API... (${RETRY_COUNT}/${MAX_RETRIES})"
    sleep 2
done

# Parse JSON (using grep/sed/awk to avoid jq dependency if possible, or assume jq is present?)
# We installed `curl` and `bash` but maybe not `jq`. `apk add jq` in Dockerfile would be good.
# For now, let's assume simple JSON structure or use a quick ruby one-liner since we have ruby.
SERVER_PUBLIC_KEY=$(echo "$SERVER_INFO" | ruby -r json -e 'puts JSON.parse($stdin.read)["public_key"]')
SERVER_ENDPOINT=$(echo "$SERVER_INFO" | ruby -r json -e 'puts JSON.parse($stdin.read)["endpoint"]')

if [ -z "$SERVER_PUBLIC_KEY" ] || [ -z "$SERVER_ENDPOINT" ]; then
    echo "Error: Failed to parse server info."
    echo "Response: ${SERVER_INFO}"
    exit 1
fi

# 2.5 Register this client with the exit node
echo "Registering peer with exit node..."
REGISTER_RESPONSE=$(curl -s -X POST $CURL_RESOLVE "${API_URL}/api/register-peer" \
    --connect-timeout 5 --max-time 15 \
    -H "Content-Type: application/json" \
    -d "{\"public_key\":\"${CLIENT_PUBLIC_KEY}\"}" || echo "{}")

ASSIGNED_IP=$(echo "$REGISTER_RESPONSE" | ruby -r json -e 'puts JSON.parse($stdin.read)["assigned_ip"] rescue nil')

if [ -n "$ASSIGNED_IP" ] && [ "$ASSIGNED_IP" != "nil" ]; then
    echo "Registered! Assigned IP: ${ASSIGNED_IP}"
    # Use the assigned IP from the server
    WG_CLIENT_IP="$ASSIGNED_IP"
else
    echo "Warning: Could not get assigned IP from server, using default"
    WG_CLIENT_IP="${WIREGUARD_CLIENT_IP:-10.66.66.2}"
fi
export WG_CLIENT_IP

# 2.6 Fetch Node Info for Dashboard
NODE_INFO_JSON=$(curl -s $CURL_RESOLVE --connect-timeout 5 --max-time 15 "${API_URL}/api/node-info" || echo "{}")
NODE_NAME=$(echo "$NODE_INFO_JSON" | ruby -r json -e 'puts JSON.parse($stdin.read)["name"] rescue "Unknown"')
NODE_LOCATION=$(echo "$NODE_INFO_JSON" | ruby -r json -e 'puts JSON.parse($stdin.read)["location"] rescue "?"')

mkdir -p /var/run/lokiguard
echo "${NODE_NAME} (${NODE_LOCATION})" > /var/run/lokiguard/current-node
echo "Connected to: ${NODE_NAME} (${NODE_LOCATION})"

echo "Server Public Key: ${SERVER_PUBLIC_KEY}"
echo "Server Endpoint: ${SERVER_ENDPOINT}"

# 3. Generate WireGuard Config
export PRIVATE_KEY="${CLIENT_PRIVATE_KEY}"
# WG_CLIENT_IP already set above
export SERVER_PUBLIC_KEY="${SERVER_PUBLIC_KEY}"

# Force IPv4 resolution for WireGuard Endpoint
if echo "$SERVER_ENDPOINT" | grep -q '[a-zA-Z]'; then
    HOSTNAME=$(echo "$SERVER_ENDPOINT" | cut -d':' -f1)
    PORT=$(echo "$SERVER_ENDPOINT" | cut -d':' -f2)
    RESOLVED=$(getent hosts "$HOSTNAME" 2>/dev/null | awk '{print $1}' | grep '\.' | head -1)
    if [ -n "$RESOLVED" ]; then
        SERVER_ENDPOINT="${RESOLVED}:${PORT}"
        echo "Resolved WireGuard endpoint to IPv4: ${SERVER_ENDPOINT}"
    fi
fi
export SERVER_ENDPOINT="${SERVER_ENDPOINT}"
export DNS_SERVER="${DNS_SERVER:-9.9.9.9}"

echo "Generating WireGuard config..."
envsubst < "${WG_TEMPLATE}" > "${WG_CONFIG}"

# 4. Start WireGuard
# Only start if we are in "fast" mode or if we want to ensure connectivity?
# Usually `wg-quick up wg0`
# Check if interface exists
if ip link show wg0 > /dev/null 2>&1; then
    echo "Interface wg0 already exists. Restarting..."
    wg-quick down wg0 || true
fi

echo "Starting WireGuard interface..."
wg-quick up wg0

# 5. Verify
wg show wg0

echo "WireGuard client setup complete."
