#!/bin/bash
set -e

# Usage: ./switch-mode.sh <fast|stealth>
MODE=$1
SCRIPTS_DIR="/opt/lokiguard/scripts"
WG_CLIENT_SCRIPT="${SCRIPTS_DIR}/wireguard-client.sh"
KILL_SWITCH_SCRIPT="${SCRIPTS_DIR}/kill-switch.sh"
CURRENT_NODE_FILE="/var/run/lokiguard/current-node-url"
RESOLVED_IP_FILE="/var/run/lokiguard/resolved-ip"

echo "Switching to mode: ${MODE}"

# 0. Pre-resolve DNS BEFORE kill switch (while network is still open)
# Get the exit node URL (host:port format)
EXIT_NODE_URL=""
if [ -f "$CURRENT_NODE_FILE" ]; then
    EXIT_NODE_URL=$(cat "$CURRENT_NODE_FILE")
fi
if [ -z "$EXIT_NODE_URL" ]; then
    EXIT_NODE_URL=$(echo "$EXIT_NODES" | cut -d',' -f1)
fi

if [ -n "$EXIT_NODE_URL" ]; then
    # Extract hostname from host:port
    HOSTNAME=$(echo "$EXIT_NODE_URL" | cut -d':' -f1)
    PORT=$(echo "$EXIT_NODE_URL" | cut -d':' -f2)
    
    # Resolve DNS now while network is open
    echo "Pre-resolving DNS for ${HOSTNAME}..."
    RESOLVED_IP=$(getent hosts "$HOSTNAME" 2>/dev/null | awk '{print $1}' | head -1)
    
    if [ -n "$RESOLVED_IP" ]; then
        echo "  Resolved ${HOSTNAME} -> ${RESOLVED_IP}"
        # Save resolved IP for later use
        echo "${RESOLVED_IP}:${PORT}" > "$RESOLVED_IP_FILE"
        # Also update the current node URL with the IP
        echo "${RESOLVED_IP}:${PORT}" > "$CURRENT_NODE_FILE"
        export EXIT_NODE_API_URL="${RESOLVED_IP}:${PORT}"
    else
        echo "  Warning: Could not resolve ${HOSTNAME}, will try with hostname"
    fi
fi

# 0.5 Tear down old VPN interfaces completely
echo "Tearing down old VPN interfaces to avoid routing loops..."
wg-quick down wg0 >/dev/null 2>&1 || true
ip link delete wg0 >/dev/null 2>&1 || true
ip link delete tun0 >/dev/null 2>&1 || true
# Ensure WireGuard policy routing rules are removed
ip rule del lookup 51820 >/dev/null 2>&1 || true
ip rule del table 51820 >/dev/null 2>&1 || true

# 1. Reset Firewall to Safe State (Kill Switch)
if [ -f "$KILL_SWITCH_SCRIPT" ]; then
    bash "$KILL_SWITCH_SCRIPT"
else
    echo "Error: Kill switch script not found at $KILL_SWITCH_SCRIPT"
    exit 1
fi

# 2. Helper to manage Bootstrap Traffic (DNS + API)
setup_bootstrap() {
    echo "Setting up bootstrap chain..."
    iptables -N BOOTSTRAP 2>/dev/null || iptables -F BOOTSTRAP
    iptables -A OUTPUT -j BOOTSTRAP
    
    # Allow DNS (to resolve API URL)
    iptables -A BOOTSTRAP -p udp --dport 53 -j ACCEPT
    iptables -A BOOTSTRAP -p tcp --dport 53 -j ACCEPT
    
    # Allow HTTP/HTTPS (to contact API) - include 8080 for dev/non-standard ports
    iptables -A BOOTSTRAP -p tcp --dport 80 -j ACCEPT
    iptables -A BOOTSTRAP -p tcp --dport 443 -j ACCEPT
    iptables -A BOOTSTRAP -p tcp --dport 8080 -j ACCEPT
    
    # Allow NTP
    iptables -A BOOTSTRAP -p udp --dport 123 -j ACCEPT
}

cleanup_bootstrap() {
    echo "Cleaning up bootstrap rules..."
    # We remove the jump to BOOTSTRAP, effectively disabling it
    iptables -D OUTPUT -j BOOTSTRAP || true
    iptables -F BOOTSTRAP
    iptables -X BOOTSTRAP
}

# 3. Mode Specific Logic
case $MODE in
    fast)
        echo "Initializing Fast Mode (WireGuard)..."
        setup_bootstrap
        
        # Run WireGuard setup
        if [ -f "$WG_CLIENT_SCRIPT" ]; then
            bash "$WG_CLIENT_SCRIPT"
        else
            echo "Error: WireGuard script not found."
            exit 1
        fi
        
        # Get VPN Endpoint from config
        WG_CONF="/etc/wireguard/wg0.conf"
        if [ -f "$WG_CONF" ]; then
             ENDPOINT=$(grep "Endpoint" "$WG_CONF" | awk '{print $3}' | cut -d: -f1)
             PORT=$(grep "Endpoint" "$WG_CONF" | awk '{print $3}' | cut -d: -f2)
             
             echo "Allowing VPN traffic to ${ENDPOINT}:${PORT}..."
             # Permanent rule for VPN tunnel traffic
             iptables -A OUTPUT -o wlan0 -p udp -d "$ENDPOINT" --dport "$PORT" -j ACCEPT
             
             # Routing Rules
             echo "Applying Routing Rules for wg0..."
             # Forward traffic from wlan1 to wg0
             iptables -A FORWARD -i wlan1 -o wg0 -j ACCEPT
             iptables -A FORWARD -i wg0 -o wlan1 -m state --state ESTABLISHED,RELATED -j ACCEPT
             
             # NAT
             iptables -t nat -A POSTROUTING -o wg0 -j MASQUERADE
             
             # Lock down: Remove bootstrap rules (DNS/HTTP via wlan0)
             # Now traffic must go through wg0 (allowed by default route + established VPN tunnel)
             cleanup_bootstrap
             
        else
             echo "Error: WireGuard config generation failed."
             exit 1
        fi
        ;;
        
    stealth)
        echo "Initializing Stealth Mode (V2Ray)..."
        setup_bootstrap
        
        # Run V2Ray setup
        V2RAY_SCRIPT="/opt/lokiguard/scripts/v2ray-client.sh"
        if [ -f "$V2RAY_SCRIPT" ]; then
            bash "$V2RAY_SCRIPT"
        else
            echo "Error: V2Ray script not found."
            exit 1
        fi
        
        # Wait for tun0 interface to appear (V2Ray creates it)
        echo "Waiting for tun0 interface..."
        MAX_RETRIES=10
        COUNT=0
        while ! ip link show tun0 >/dev/null 2>&1; do
            sleep 1
            COUNT=$((COUNT+1))
            if [ "$COUNT" -ge "$MAX_RETRIES" ]; then
                 echo "Error: tun0 interface did not appear."
                 exit 1
            fi
        done
        
        # Bring up tun0 and assign dummy IP/subnet if V2Ray didn't (V2Ray V5 TUN usually handles this internally or requires external ip command)
        # Note: V2Ray 'tun' protocol usually just opens the FD. We might need to assign IP address to it to route packets TO it?
        # Actually Linux 'tun' device needs an IP to receive packets routed to it via routing table.
        # Let's assign a private range like 10.255.0.1/30
        ip addr add 10.255.0.1/30 dev tun0 || true
        ip link set dev tun0 up
        
        echo "Configuring routing for V2Ray (tun0)..."
        
        # IMPORTANT: We must allow V2Ray to contact the Exit Node IP directly via wlan0 
        # WITHOUT going through tun0 (loops).
        # We need the Exit Node IP. Since v2ray-client.sh exported it, we might need to source it or grep it.
        # But `v2ray-client.sh` was run in subshell `bash script`. We don't have its variables.
        # We can read the config file to find the address.
        CONFIG_FILE="/etc/lokiguard/v2ray/config.json"
        EXIT_NODE_IP=$(grep -o '"address": "[^"]*"' "$CONFIG_FILE" | head -1 | cut -d'"' -f4)
        
        if [ -n "$EXIT_NODE_IP" ]; then
             echo "Allowing encrypted traffic to $EXIT_NODE_IP via wlan0..."
             iptables -A OUTPUT -o wlan0 -d "$EXIT_NODE_IP" -j ACCEPT
        else
             echo "Warning: Could not detect Exit Node IP for exclusion. Potential loop!"
        fi

        # Forward traffic from wlan1 to tun0
        iptables -A FORWARD -i wlan1 -o tun0 -j ACCEPT
        iptables -A FORWARD -i tun0 -o wlan1 -m state --state ESTABLISHED,RELATED -j ACCEPT
        
        # NAT
        iptables -t nat -A POSTROUTING -o tun0 -j MASQUERADE
        
        # Remove bootstrap rules
        cleanup_bootstrap
        ;;
        
    *)
        echo "Invalid mode: $MODE"
        echo "Usage: $0 <fast|stealth>"
        exit 1
        ;;
esac

# 4. Cleanup Bootstrap Rules?
# Ideally we explicitly remove the general HTTP/HTTPS rules and only leave the VPN endpoint rules.
# But for now, keeping them allows re-keying/API polling.
# To be strictly secure, we should restrict API access to specific IPs.
# FUTURE IMPROVEMENT: Lock down bootstrap rules.

echo "Mode switch complete."
