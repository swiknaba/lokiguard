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
cat > "${CONFIG_DIR}/config.json" << EOF
{
  "log": {
    "loglevel": "warning",
    "access": "/var/log/v2ray/access.log",
    "error": "/var/log/v2ray/error.log"
  },
  "inbounds": [
    {
      "port": ${TLS_PORT},
      "protocol": "vmess",
      "settings": {
        "clients": [
          {
            "id": "${V2RAY_UUID}",
            "alterId": 0
          }
        ]
      },
      "streamSettings": {
        "network": "ws",
        "security": "tls",
        "tlsSettings": {
          "certificates": [
            {
              "certificateFile": "${CONFIG_DIR}/cert.pem",
              "keyFile": "${CONFIG_DIR}/key.pem"
            }
          ],
          "alpn": ["h2", "http/1.1"]
        },
        "wsSettings": {
          "path": "${WS_PATH}",
          "headers": {
            "Host": "cdn.example.com"
          }
        }
      }
    },
    {
      "port": ${UDP_PORT},
      "protocol": "vmess",
      "settings": {
        "clients": [
          {
            "id": "${V2RAY_UUID}",
            "alterId": 0
          }
        ]
      },
      "streamSettings": {
        "network": "kcp",
        "kcpSettings": {
          "mtu": 1350,
          "tti": 50,
          "uplinkCapacity": 5,
          "downlinkCapacity": 100,
          "congestion": false,
          "readBufferSize": 2,
          "writeBufferSize": 2,
          "header": {
            "type": "dtls"
          }
        }
      }
    }
  ],
  "outbounds": [
    {
      "protocol": "freedom",
      "settings": {}
    }
  ]
}
EOF

echo "Starting V2Ray server..."
echo "=================================="

exec v2ray run -config "${CONFIG_DIR}/config.json"
