#!/bin/bash
set -e

CONFIG_DIR="/data"
TLS_PORT="${V2RAY_TLS_PORT:-443}"
UDP_PORT="${V2RAY_UDP_PORT:-8443}"

echo "=== LokiGuard V2Ray Server ==="
echo "TLS Port: ${TLS_PORT}"
echo "mKCP Port: ${UDP_PORT}"

# Generate UUID if not provided
if [ -z "${V2RAY_UUID}" ]; then
    if [ -f "${CONFIG_DIR}/uuid" ]; then
        V2RAY_UUID=$(cat "${CONFIG_DIR}/uuid")
    else
        V2RAY_UUID=$(cat /proc/sys/kernel/random/uuid)
        echo "${V2RAY_UUID}" > "${CONFIG_DIR}/uuid"
        echo "Generated new UUID"
    fi
fi
echo "UUID: ${V2RAY_UUID}"

# Generate self-signed certificate if not exists
if [ ! -f "${CONFIG_DIR}/cert.pem" ]; then
    echo "Generating self-signed TLS certificate..."
    openssl req -x509 -newkey rsa:4096 \
        -keyout "${CONFIG_DIR}/key.pem" \
        -out "${CONFIG_DIR}/cert.pem" \
        -days 365 -nodes \
        -subj "/CN=cdn.example.com"
    echo "Certificate generated"
fi

# Generate random WebSocket path
if [ ! -f "${CONFIG_DIR}/ws_path" ]; then
    WS_PATH="/$(head /dev/urandom | tr -dc a-z0-9 | head -c 16)"
    echo "${WS_PATH}" > "${CONFIG_DIR}/ws_path"
else
    WS_PATH=$(cat "${CONFIG_DIR}/ws_path")
fi
echo "WebSocket Path: ${WS_PATH}"

# Create V2Ray configuration
# Export variables for envsubst
export TLS_PORT
export UDP_PORT
export V2RAY_UUID
export CONFIG_DIR
export WS_PATH

# Generate V2Ray configuration
echo "Generating configuration from template..."
envsubst < /etc/v2ray/config.json.template > "${CONFIG_DIR}/config.json"

echo "Starting V2Ray server..."
echo "=================================="

exec v2ray run -config "${CONFIG_DIR}/config.json"
