#!/bin/bash
set -e

CONFIG_DIR="/data"
WG_INTERFACE="wg0"
WG_PORT="${WIREGUARD_PORT:-51820}"
WG_SUBNET="${WIREGUARD_SUBNET:-10.66.66.0/24}"
WG_SERVER_IP="${WIREGUARD_SERVER_IP:-10.66.66.1}"

echo "=== LokiGuard WireGuard Server ==="
echo "Port: ${WG_PORT}"
echo "Subnet: ${WG_SUBNET}"
echo "Server IP: ${WG_SERVER_IP}"

# Generate keys if they don't exist
if [ ! -f "${CONFIG_DIR}/privatekey" ]; then
    echo "Generating WireGuard keys..."
    wg genkey | tee "${CONFIG_DIR}/privatekey" | wg pubkey > "${CONFIG_DIR}/publickey"
    chmod 600 "${CONFIG_DIR}/privatekey"
    echo "Keys generated successfully"
fi

PRIVATE_KEY=$(cat "${CONFIG_DIR}/privatekey")
PUBLIC_KEY=$(cat "${CONFIG_DIR}/publickey")
echo "Public Key: ${PUBLIC_KEY}"

# Create WireGuard config if it doesn't exist or regenerate it
# Export variables for envsubst
export PRIVATE_KEY
export WG_SERVER_IP
export WG_PORT

# Generate WireGuard config from template
echo "Generating configuration from template..."
envsubst < /etc/wireguard/wg0.conf.template > "${CONFIG_DIR}/wg0.conf"

# Bring up the interface
echo "Starting WireGuard interface..."
wg-quick up "${CONFIG_DIR}/wg0.conf"

echo "WireGuard server started successfully"
echo "=================================="

# Keep container running and show status periodically
while true; do
    sleep 60
    echo "--- WireGuard Status ---"
    wg show || true
done
