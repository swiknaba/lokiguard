#!/bin/bash
set -e

CONFIG_DIR="/data"
INTERNAL_PORT="${V2RAY_INTERNAL_PORT:-10443}"

echo "=== LokiGuard V2Ray Server ==="
echo "Internal Port: ${INTERNAL_PORT} (TLS terminated by nginx)"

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

# WebSocket path: use V2RAY_WS_PATH env var if set, otherwise read from volume or generate
if [ -n "${V2RAY_WS_PATH}" ]; then
    WS_PATH="${V2RAY_WS_PATH}"
elif [ -f "${CONFIG_DIR}/ws_path" ]; then
    WS_PATH=$(cat "${CONFIG_DIR}/ws_path")
else
    WS_PATH="/$(head /dev/urandom | tr -dc a-z0-9 | head -c 16)"
    echo "${WS_PATH}" > "${CONFIG_DIR}/ws_path"
fi
echo "WebSocket Path: ${WS_PATH}"

# Export variables for envsubst
export INTERNAL_PORT
export V2RAY_UUID
export CONFIG_DIR
export WS_PATH

# Generate V2Ray configuration
echo "Generating configuration from template..."
envsubst < /etc/v2ray/config.json.template > "${CONFIG_DIR}/config.json"

echo "Starting V2Ray server..."
echo "=================================="

exec v2ray run -config "${CONFIG_DIR}/config.json"
