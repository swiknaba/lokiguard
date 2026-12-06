#!/bin/bash
set +x
set -euo pipefail
umask 077

CONFIG_DIR="/data"
WG_INTERFACE="wg0"
WG_PORT="${WIREGUARD_PORT:-51820}"
WG_SERVER_IP="${WIREGUARD_SERVER_IP:-10.66.66.1}"

echo "=== LokiGuard WireGuard Server ==="
echo "Port: ${WG_PORT}"
echo "Server IP: ${WG_SERVER_IP}"

# Generate keys if they don't exist
if [ ! -f "${CONFIG_DIR}/privatekey" ]; then
    echo "Generating WireGuard keys..."
    (
        temp_key=$(mktemp "${CONFIG_DIR}/.privatekey.XXXXXX")
        trap 'rm -f "$temp_key"' EXIT
        wg genkey > "$temp_key"
        mv "$temp_key" "${CONFIG_DIR}/privatekey"
    )
fi

PRIVATE_KEY=$(cat "${CONFIG_DIR}/privatekey")
PUBLIC_KEY=$(wg pubkey < "${CONFIG_DIR}/privatekey" 2>/dev/null)
# The API and the operator command read the public key from the peers volume.
public_file=$(mktemp /peers/.publickey.XXXXXX)
trap 'rm -f "$public_file"' EXIT
printf '%s\n' "$PUBLIC_KEY" > "$public_file"
chmod 644 "$public_file"
mv "$public_file" /peers/publickey
echo "Public Key: ${PUBLIC_KEY}"

# Create WireGuard config if it doesn't exist or regenerate it
# Export variables for envsubst
export PRIVATE_KEY
export WG_SERVER_IP
export WG_PORT

# Generate WireGuard config from template
echo "Generating configuration from template..."
tmp_config=$(mktemp "${CONFIG_DIR}/.wg0.XXXXXX")
trap 'rm -f "$public_file" "$tmp_config"' EXIT
envsubst < /etc/wireguard/wg0.conf.template > "$tmp_config"
unset PRIVATE_KEY
bash /render-peers.sh /peers /psks >> "$tmp_config"
mv "$tmp_config" "${CONFIG_DIR}/wg0.conf"

# Bring up the interface
echo "Starting WireGuard interface..."
if ! wg-quick up "${CONFIG_DIR}/wg0.conf" >/dev/null 2>&1; then
    echo 'Could not start WireGuard. Check the server configuration locally.' >&2
    exit 1
fi

echo "WireGuard server started successfully"
echo "=================================="

# Keep container running and show status periodically
while true; do
    sleep 60
    echo "--- WireGuard Status ---"
    WG_HIDE_KEYS=always wg show wg0 || true
done
