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
        echo "Generated new UUID"
    fi
fi
# The API publishes the UUID from this file, so it must match an override too.
echo "${V2RAY_UUID}" > "${CONFIG_DIR}/uuid"
echo "UUID: ${V2RAY_UUID}"

# Traefik routes only this path, so a generated path could never receive traffic.
WS_PATH="${V2RAY_WS_PATH:?V2RAY_WS_PATH is required}"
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
