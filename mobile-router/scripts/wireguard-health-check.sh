#!/bin/bash

# Simple health check for WireGuard connection
# Returns 0 if healthy, 1 if unhealthy

WG_INTERFACE="wg0"
CHECK_TARGET="9.9.9.9" # Cloudflare DNS as connectivity check

if ! ip link show "$WG_INTERFACE" > /dev/null 2>&1; then
    echo "WireGuard interface $WG_INTERFACE down."
    exit 1
fi

# Check handshake time (optional, requires parsing `wg show`)
LAST_HANDSHAKE=$(wg show "$WG_INTERFACE" latest-handshakes | awk '{print $2}')

if [ "$LAST_HANDSHAKE" -eq 0 ]; then
     echo "No handshake established."
     exit 1
fi

# Ping check
if ping -c 1 -W 2 "$CHECK_TARGET" > /dev/null 2>&1; then
    echo "Connection healthy."
    exit 0
else
    echo "Connection failed (ping)."
    exit 1
fi
