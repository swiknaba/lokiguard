#!/bin/bash
# health-check.sh

# Config
INTERVAL="${HEALTH_CHECK_INTERVAL:-30}"
MAX_FAILURES="${HEALTH_CHECK_FAILURES:-3}"
TARGET_IP="8.8.8.8"
FAIL_COUNT=0
SCRIPTS_DIR="/opt/lokiguard/scripts"

echo "Starting Health Check Monitor (Interval: ${INTERVAL}s, Max Failures: ${MAX_FAILURES})"

check_connection() {
    # Check if we are connected (VPN interface or proxy process exists)
    if ip link show wg0 >/dev/null 2>&1; then
        IFACE="wg0"
    elif pgrep -f v2ray > /dev/null 2>&1; then
        # V2Ray stealth mode uses dokodemo-door (transparent proxy), not tun0
        # Verify it's actually listening on our proxy port
        if ss -tlnp 2>/dev/null | grep -q ':12345'; then
            return 0
        fi
        echo "V2Ray process running but not listening on port 12345."
        return 1
    else
        # No VPN interface or proxy detected.
        if [ -f "/var/run/lokiguard/portal-mode" ]; then
             return 0 # Scan is paused in portal mode
        fi
        
        # If we are supposed to be connected but aren't
        MODE=$(cat /var/run/lokiguard/current-mode 2>/dev/null || echo "none")
        if [ "$MODE" != "none" ] && [ "$MODE" != "off" ]; then
             echo "VPN interface/process missing in mode $MODE."
             return 1
        fi
        return 0 # Idle/Just started
    fi

    # Ping check for WireGuard (interface-based VPN)
    if ping -c 1 -W 5 -I "$IFACE" "$TARGET_IP" >/dev/null 2>&1; then
        return 0
    else
        return 1
    fi
}

while true; do
    if check_connection; then
        if [ $FAIL_COUNT -gt 0 ]; then
            echo "Health check recovered."
        fi
        FAIL_COUNT=0
    else
        FAIL_COUNT=$((FAIL_COUNT + 1))
        echo "Health check failed (${FAIL_COUNT}/${MAX_FAILURES})"
        
        if [ $FAIL_COUNT -ge $MAX_FAILURES ]; then
            echo "Max failures reached. Triggering failover..."
            if [ -f "${SCRIPTS_DIR}/failover.sh" ]; then
                bash "${SCRIPTS_DIR}/failover.sh"
                # Reset count to avoid loop while failover happens
                # Failover script should take some time or restart connectivity
                FAIL_COUNT=0 
                # Wait extra time for failover to complete
                sleep 20
            else
                echo "Error: failover.sh not found!"
            fi
        fi
    fi
    sleep "$INTERVAL"
done
