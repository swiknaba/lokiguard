#!/bin/bash
set -e

CONFIG_DIR="/data"
XRAY_INTERNAL_PORT="${XRAY_INTERNAL_PORT:-10444}"

echo "=== LokiGuard Xray VLESS+Reality Server ==="
echo "Internal Port: ${XRAY_INTERNAL_PORT}"

# Generate UUID if not provided
if [ -z "${VLESS_UUID}" ]; then
    if [ -f "${CONFIG_DIR}/uuid" ]; then
        VLESS_UUID=$(cat "${CONFIG_DIR}/uuid")
    else
        VLESS_UUID=$(cat /proc/sys/kernel/random/uuid)
        echo "${VLESS_UUID}" > "${CONFIG_DIR}/uuid"
        echo "Generated new UUID"
    fi
fi
echo "UUID: ${VLESS_UUID}"

# Generate Reality x25519 keypair if not provided
if [ -z "${VLESS_REALITY_PRIVATE_KEY}" ]; then
    if [ -f "${CONFIG_DIR}/private_key" ]; then
        VLESS_REALITY_PRIVATE_KEY=$(cat "${CONFIG_DIR}/private_key")
    else
        echo "Generating Reality x25519 keypair..."
        KEYPAIR=$(xray x25519)
        VLESS_REALITY_PRIVATE_KEY=$(echo "$KEYPAIR" | awk -F': *' '/^(Private key|PrivateKey):/ {print $2; exit}')
        VLESS_REALITY_PUBLIC_KEY=$(echo "$KEYPAIR" | awk -F': *' '/^(Public key|Password \(PublicKey\)):/ {print $2; exit}')
        echo "${VLESS_REALITY_PRIVATE_KEY}" > "${CONFIG_DIR}/private_key"
        echo "${VLESS_REALITY_PUBLIC_KEY}" > "${CONFIG_DIR}/public_key"
        echo "Generated new keypair"
    fi
fi
echo "Private Key: ${VLESS_REALITY_PRIVATE_KEY:0:8}..."

# Derive public key from private key (idempotent — ensures public_key file always exists)
if [ ! -f "${CONFIG_DIR}/public_key" ]; then
    VLESS_REALITY_PUBLIC_KEY=$(xray x25519 -i "${VLESS_REALITY_PRIVATE_KEY}" 2>/dev/null | awk -F': *' '/^(Public key|Password \(PublicKey\)):/ {print $2; exit}')
    if [ -n "${VLESS_REALITY_PUBLIC_KEY}" ]; then
        echo "${VLESS_REALITY_PUBLIC_KEY}" > "${CONFIG_DIR}/public_key"
    fi
fi
echo "Public Key: $(cat "${CONFIG_DIR}/public_key" 2>/dev/null || echo 'N/A')"

# Generate short ID if not provided
if [ -z "${VLESS_REALITY_SHORT_ID}" ]; then
    if [ -f "${CONFIG_DIR}/short_id" ]; then
        VLESS_REALITY_SHORT_ID=$(cat "${CONFIG_DIR}/short_id")
    else
        VLESS_REALITY_SHORT_ID=$(head /dev/urandom | tr -dc 'a-f0-9' | head -c 16)
        echo "${VLESS_REALITY_SHORT_ID}" > "${CONFIG_DIR}/short_id"
        echo "Generated new short ID"
    fi
fi
echo "Short ID: ${VLESS_REALITY_SHORT_ID}"

# Per-SNI internal ports (Traefik routes each SNI to the correct port)
export XRAY_PORT_WHATSAPP="${XRAY_PORT_WHATSAPP:-10444}"
export XRAY_PORT_TEAMS="${XRAY_PORT_TEAMS:-10445}"
export XRAY_PORT_SLACK="${XRAY_PORT_SLACK:-10446}"
export XRAY_PORT_DISCORD="${XRAY_PORT_DISCORD:-10447}"

# Export variables for envsubst
export VLESS_UUID
export VLESS_REALITY_PRIVATE_KEY
export VLESS_REALITY_SHORT_ID

echo "Ports: WhatsApp=${XRAY_PORT_WHATSAPP} Teams=${XRAY_PORT_TEAMS} Slack=${XRAY_PORT_SLACK} Discord=${XRAY_PORT_DISCORD}"

# Generate Xray configuration
echo "Generating configuration from template..."
envsubst < /etc/xray/config.json.template > "${CONFIG_DIR}/config.json"

echo "Starting Xray VLESS+Reality server..."
echo "=================================="

exec xray run -config "${CONFIG_DIR}/config.json"
