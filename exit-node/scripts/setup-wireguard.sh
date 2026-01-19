#!/bin/bash
set -e

CONFIG_DIR="/data"
WG_INTERFACE="wg0"
WG_PORT="${WIREGUARD_PORT:-51820}"

echo "Configuring WireGuard on Exit Node..."

# Run the entrypoint script (which generates keys/config) in a dry-run or manual mode?
# Actually, this is likely a host-side setup script or a helper for the container?
# Based on the issue description, `setup-wireguard.sh` seems to be a helper to manually trigger setup or verify it.

# Let's make it a helper that ensures directories exist and keys are generated if running outside docker or for testing
mkdir -p "${CONFIG_DIR}"

if [ ! -f "${CONFIG_DIR}/privatekey" ]; then
    echo "Generating WireGuard keys..."
    wg genkey | tee "${CONFIG_DIR}/privatekey" | wg pubkey > "${CONFIG_DIR}/publickey"
    chmod 600 "${CONFIG_DIR}/privatekey"
fi

if [ ! -f "${CONFIG_DIR}/wg0.conf.template" ]; then
    echo "Warning: wg0.conf.template not found in ${CONFIG_DIR}."
fi

echo "WireGuard keys configured in ${CONFIG_DIR}"
cat "${CONFIG_DIR}/publickey"
