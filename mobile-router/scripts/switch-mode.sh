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

# 0. Restore upstream DNS BEFORE anything else
# Previous mode switch may have set resolv.conf to 9.9.9.9 (tunnel DNS).
# We need the home router's DNS to pre-resolve hostnames.
UPSTREAM_GW=$(ip route show default 2>/dev/null | awk '{print $3}' | head -1)
if [ -n "$UPSTREAM_GW" ]; then
    echo "nameserver ${UPSTREAM_GW}" > /etc/resolv.conf
fi

# 0.1 Pre-resolve DNS BEFORE kill switch (while network is still open)
# Get the exit node URL (host:port format)
EXIT_NODE_URL=""
if [ -f "$CURRENT_NODE_FILE" ]; then
    EXIT_NODE_URL=$(cat "$CURRENT_NODE_FILE")
fi
if [ -z "$EXIT_NODE_URL" ]; then
    EXIT_NODE_URL=$(echo "$EXIT_NODES" | cut -d',' -f1)
fi

if [ -n "$EXIT_NODE_URL" ]; then
    # Extract hostname and optional port from host[:port] format
    HOSTNAME=$(echo "$EXIT_NODE_URL" | cut -d':' -f1)
    PORT=$(echo "$EXIT_NODE_URL" | cut -s -d':' -f2)
    # Default to 443 when no port is specified (Traefik serves HTTPS on 443)
    if [ -z "$PORT" ]; then
        PORT="443"
    fi
    
    # Resolve DNS now while network is open (force IPv4 to avoid broken IPv6 routes on sketchy hotel WiFi)
    echo "Pre-resolving DNS for ${HOSTNAME} (IPv4 only)..."
    RESOLVED_IP=$(getent hosts "$HOSTNAME" 2>/dev/null | awk '{print $1}' | grep '\.' | head -1)
    if [ -n "$RESOLVED_IP" ]; then
        echo "  Resolved ${HOSTNAME} -> IPv4: ${RESOLVED_IP}"
        echo "${RESOLVED_IP}" > "$RESOLVED_IP_FILE"
        export EXIT_NODE_API_URL="https://${HOSTNAME}:${PORT}"
    else
        echo "  Warning: Could not resolve ${HOSTNAME}, will try with hostname"
        export EXIT_NODE_API_URL="https://${HOSTNAME}:${PORT}"
        rm -f "$RESOLVED_IP_FILE"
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
    for ipt in iptables ip6tables; do
        $ipt -N BOOTSTRAP 2>/dev/null || $ipt -F BOOTSTRAP 2>/dev/null || true
        $ipt -A OUTPUT -j BOOTSTRAP 2>/dev/null || true
        
        # Allow DNS (to resolve API URL)
        $ipt -A BOOTSTRAP -p udp --dport 53 -j ACCEPT 2>/dev/null || true
        $ipt -A BOOTSTRAP -p tcp --dport 53 -j ACCEPT 2>/dev/null || true
        
        # Allow HTTP/HTTPS (to contact API)
        $ipt -A BOOTSTRAP -p tcp --dport 80 -j ACCEPT 2>/dev/null || true
        $ipt -A BOOTSTRAP -p tcp --dport 443 -j ACCEPT 2>/dev/null || true
        
        # Allow NTP
        $ipt -A BOOTSTRAP -p udp --dport 123 -j ACCEPT 2>/dev/null || true
    done
}

cleanup_bootstrap() {
    echo "Cleaning up bootstrap rules..."
    for ipt in iptables ip6tables; do
        $ipt -D OUTPUT -j BOOTSTRAP 2>/dev/null || true
        $ipt -F BOOTSTRAP 2>/dev/null || true
        $ipt -X BOOTSTRAP 2>/dev/null || true
    done
}

# 3. Mode Specific Logic
case $MODE in
    fast)
        echo "Initializing Fast Mode (WireGuard)..."
        bash /opt/lokiguard/scripts/kill-switch.sh
        setup_bootstrap
        
        # Run WireGuard setup
        if [ -f "$WG_CLIENT_SCRIPT" ]; then
            if ! bash "$WG_CLIENT_SCRIPT"; then
                cleanup_bootstrap
                exit 1
            fi
        else
            echo "Error: WireGuard script not found."
            cleanup_bootstrap
            exit 1
        fi
        
        # Get VPN Endpoint from config
        WG_CONF="/etc/wireguard/wg0.conf"
        if [ -f "$WG_CONF" ]; then
             ENDPOINT=$(grep "Endpoint" "$WG_CONF" | awk '{print $3}' | cut -d: -f1)
             PORT=$(grep "Endpoint" "$WG_CONF" | awk '{print $3}' | cut -d: -f2)
             
             echo "Allowing VPN traffic to ${ENDPOINT}:${PORT}..."
             # Permanent rule for VPN tunnel traffic
             iptables -A OUTPUT -o "$UPLINK_INTERFACE" -p udp -d "$ENDPOINT" --dport "$PORT" -j ACCEPT
             iptables -A OUTPUT -o "$UPLINK_INTERFACE" -p icmp -d "$ENDPOINT" -j ACCEPT
             
             # Allow all traffic OUT through the VPN tunnel itself
             iptables -A OUTPUT -o wg0 -j ACCEPT
             
             # Routing Rules
             echo "Applying Routing Rules for wg0..."
             # Forward traffic from wlan1 to wg0
             iptables -A FORWARD -i "$AP_INTERFACE" -o wg0 -j ACCEPT
             iptables -A FORWARD -i wg0 -o "$AP_INTERFACE" -m state --state ESTABLISHED,RELATED -j ACCEPT
             
             # NAT
             iptables -t nat -A POSTROUTING -o wg0 -j MASQUERADE
             
             # Point Pi's own DNS through the tunnel (not the home router)
             echo "nameserver 9.9.9.9" > /etc/resolv.conf
             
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
        bash /opt/lokiguard/scripts/kill-switch.sh
        setup_bootstrap
        
        # Run V2Ray setup (starts V2Ray with dokodemo-door on local port 12345)
        V2RAY_SCRIPT="/opt/lokiguard/scripts/v2ray-client.sh"
        if [ -f "$V2RAY_SCRIPT" ]; then
            bash "$V2RAY_SCRIPT"
        else
            echo "Error: V2Ray script not found."
            exit 1
        fi
        
        # Wait for V2Ray to start listening
        echo "Waiting for V2Ray to start..."
        MAX_RETRIES=10
        COUNT=0
        while ! ss -tlnp | grep -q ':12345'; do
            sleep 1
            COUNT=$((COUNT+1))
            if [ "$COUNT" -ge "$MAX_RETRIES" ]; then
                 echo "Error: V2Ray did not start listening on port 12345."
                 exit 1
            fi
        done
        echo "V2Ray is listening."
        
        # Read the exit node IP from the generated V2Ray config (this is the resolved IP, not a domain)
        CONFIG_FILE="/etc/lokiguard/v2ray/config.json"
        EXIT_NODE_ADDR=$(grep -o '"address": *"[^"]*"' "$CONFIG_FILE" | tail -1 | cut -d'"' -f4)

        if [ -n "$EXIT_NODE_ADDR" ]; then
             echo "Allowing encrypted V2Ray traffic to $EXIT_NODE_ADDR via wlan0..."
             # Handle both IPv4 and IPv6 addresses
             if echo "$EXIT_NODE_ADDR" | grep -q ':'; then
                 # IPv6 address — use ip6tables
                 ip6tables -A OUTPUT -o "$UPLINK_INTERFACE" -d "$EXIT_NODE_ADDR" -j ACCEPT 2>/dev/null || \
                     echo "Warning: ip6tables rule failed for $EXIT_NODE_ADDR"
                 # Also allow IPv4 Cloudflare IPs (V2Ray may connect via IPv4 too)
                 iptables -A OUTPUT -o "$UPLINK_INTERFACE" -p tcp --dport 443 -j ACCEPT
             else
                 # IPv4 address
                 iptables -A OUTPUT -o "$UPLINK_INTERFACE" -d "$EXIT_NODE_ADDR" -j ACCEPT
             fi
        else
             echo "Warning: Could not detect Exit Node IP for exclusion."
             # Allow all port 443 as fallback
             iptables -A OUTPUT -o "$UPLINK_INTERFACE" -p tcp --dport 443 -j ACCEPT
        fi

        # Allow DNS from the Pi itself (needed for public IP status check)
        iptables -A OUTPUT -o "$UPLINK_INTERFACE" -p udp --dport 53 -j ACCEPT
        
        # Allow ICMP ping to the physical API Node IP for diagnostics
        if [ -f "$RESOLVED_IP_FILE" ]; then
            REAL_IP=$(cat "$RESOLVED_IP_FILE")
            if [ -n "$REAL_IP" ]; then
                # Support IPv6 locally
                if echo "$REAL_IP" | grep -q ':'; then
                    ip6tables -A OUTPUT -o "$UPLINK_INTERFACE" -p icmpv6 -d "$REAL_IP" -j ACCEPT 2>/dev/null || true
                else
                    iptables -A OUTPUT -o "$UPLINK_INTERFACE" -p icmp -d "$REAL_IP" -j ACCEPT
                fi
            fi
        fi

        # Transparent redirect: intercept TCP from LAN clients, but EXCLUDE
        # traffic destined for the gateway itself (dashboard on port 80)
        iptables -t nat -A PREROUTING -i "$AP_INTERFACE" -p tcp -d "${LAN_SUBNET:-192.168.4.0/24}" -j RETURN
        iptables -t nat -A PREROUTING -i "$AP_INTERFACE" -p tcp -j REDIRECT --to-ports 12345
        
        # Transparent DNS redirect: intercept UDP DNS queries on port 53 from wlan1
        # and redirect them to V2Ray's dokodemo-door (port 53535) which forwards to 9.9.9.9
        iptables -t nat -A PREROUTING -i "$AP_INTERFACE" -p udp --dport 53 -j REDIRECT --to-ports 53535
        
        # Allow REDIRECT'd packets into V2Ray (they arrive at INPUT with dport 12345 and 53535)
        iptables -A INPUT -i "$AP_INTERFACE" -p tcp --dport 12345 -j ACCEPT
        iptables -A INPUT -i "$AP_INTERFACE" -p udp --dport 53535 -j ACCEPT
        # Also allow local Pi queries into the local DNS redirect, and response out
        iptables -A INPUT -i lo -p udp --dport 53535 -j ACCEPT
        iptables -A OUTPUT -o lo -p udp --dport 53535 -j ACCEPT
        
        # Transparent UDP Proxy (TPROXY)
        # We use firewall marks and the mangle table to intercept UDP and route it locally to V2Ray
        iptables -t mangle -N V2RAY-TPROXY 2>/dev/null || iptables -t mangle -F V2RAY-TPROXY
        # Provide the fwmark and redirect to dokodemo-door port 12345
        iptables -t mangle -A V2RAY-TPROXY -p udp -j TPROXY --on-port 12345 --tproxy-mark 1
        
        # Intercept UDP from the LAN (except DNS which is explicitly handled above)
        iptables -t mangle -A PREROUTING -i "$AP_INTERFACE" -p udp ! --dport 53 -j V2RAY-TPROXY
        
        # IP route rules to push marked packets to the local loopback 
        ip rule del fwmark 1 table 100 2>/dev/null || true
        ip rule add fwmark 1 table 100 2>/dev/null || true
        ip route add local 0.0.0.0/0 dev lo table 100 2>/dev/null || true

        # Forward LAN traffic (TCP NAT fallback/ICMP ping)
        iptables -A FORWARD -i "$AP_INTERFACE" -o "$UPLINK_INTERFACE" -j ACCEPT
        iptables -A FORWARD -i "$UPLINK_INTERFACE" -o "$AP_INTERFACE" -m state --state ESTABLISHED,RELATED -j ACCEPT
        
        # NAT for non-TCP traffic (UDP goes straight out, DNS already handled)
        iptables -t nat -A POSTROUTING -o "$UPLINK_INTERFACE" -j MASQUERADE
        
        # Leave Pi's own DNS using Upstream (192.168.1.1) to avoid 9.9.9.9 UDP drop by Hotel
        # LAN transparent DNS is safely intercepted by PREROUTING above.
        
        # Remove bootstrap rules
        cleanup_bootstrap
        ;;

    ghost)
        echo "Initializing Ghost Mode (VLESS+Reality)..."
        bash /opt/lokiguard/scripts/kill-switch.sh
        setup_bootstrap

        # Run VLESS+Reality setup (starts Xray with dokodemo-door on local port 12345)
        VLESS_SCRIPT="/opt/lokiguard/scripts/vless-client.sh"
        if [ -f "$VLESS_SCRIPT" ]; then
            bash "$VLESS_SCRIPT"
        else
            echo "Error: VLESS client script not found."
            exit 1
        fi

        # Wait for Xray to start listening
        echo "Waiting for Xray to start..."
        MAX_RETRIES=10
        COUNT=0
        while ! ss -tlnp | grep -q ':12345'; do
            sleep 1
            COUNT=$((COUNT+1))
            if [ "$COUNT" -ge "$MAX_RETRIES" ]; then
                 echo "Error: Xray did not start listening on port 12345."
                 exit 1
            fi
        done
        echo "Xray is listening."

        # Read the exit node IP from the generated Xray config
        CONFIG_FILE="/etc/lokiguard/xray/config.json"
        EXIT_NODE_ADDR=$(grep -o '"address": *"[^"]*"' "$CONFIG_FILE" | tail -1 | cut -d'"' -f4)

        if [ -n "$EXIT_NODE_ADDR" ]; then
             echo "Allowing encrypted VLESS traffic to $EXIT_NODE_ADDR via wlan0..."
             if echo "$EXIT_NODE_ADDR" | grep -q ':'; then
                 ip6tables -A OUTPUT -o "$UPLINK_INTERFACE" -d "$EXIT_NODE_ADDR" -j ACCEPT 2>/dev/null || \
                     echo "Warning: ip6tables rule failed for $EXIT_NODE_ADDR"
                 iptables -A OUTPUT -o "$UPLINK_INTERFACE" -p tcp --dport 443 -j ACCEPT
             else
                 iptables -A OUTPUT -o "$UPLINK_INTERFACE" -d "$EXIT_NODE_ADDR" -j ACCEPT
             fi
        else
             echo "Warning: Could not detect Exit Node IP for exclusion."
             iptables -A OUTPUT -o "$UPLINK_INTERFACE" -p tcp --dport 443 -j ACCEPT
        fi

        # Allow DNS from the Pi itself (needed for public IP status check)
        iptables -A OUTPUT -o "$UPLINK_INTERFACE" -p udp --dport 53 -j ACCEPT

        # Allow ICMP ping to the physical API Node IP for diagnostics
        if [ -f "$RESOLVED_IP_FILE" ]; then
            REAL_IP=$(cat "$RESOLVED_IP_FILE")
            if [ -n "$REAL_IP" ]; then
                if echo "$REAL_IP" | grep -q ':'; then
                    ip6tables -A OUTPUT -o "$UPLINK_INTERFACE" -p icmpv6 -d "$REAL_IP" -j ACCEPT 2>/dev/null || true
                else
                    iptables -A OUTPUT -o "$UPLINK_INTERFACE" -p icmp -d "$REAL_IP" -j ACCEPT
                fi
            fi
        fi

        # Transparent redirect (same as stealth mode)
        iptables -t nat -A PREROUTING -i "$AP_INTERFACE" -p tcp -d "${LAN_SUBNET:-192.168.4.0/24}" -j RETURN
        iptables -t nat -A PREROUTING -i "$AP_INTERFACE" -p tcp -j REDIRECT --to-ports 12345

        iptables -t nat -A PREROUTING -i "$AP_INTERFACE" -p udp --dport 53 -j REDIRECT --to-ports 53535

        iptables -A INPUT -i "$AP_INTERFACE" -p tcp --dport 12345 -j ACCEPT
        iptables -A INPUT -i "$AP_INTERFACE" -p udp --dport 53535 -j ACCEPT
        iptables -A INPUT -i lo -p udp --dport 53535 -j ACCEPT
        iptables -A OUTPUT -o lo -p udp --dport 53535 -j ACCEPT

        # Transparent UDP Proxy (TPROXY)
        iptables -t mangle -N V2RAY-TPROXY 2>/dev/null || iptables -t mangle -F V2RAY-TPROXY
        iptables -t mangle -A V2RAY-TPROXY -p udp -j TPROXY --on-port 12345 --tproxy-mark 1
        iptables -t mangle -A PREROUTING -i "$AP_INTERFACE" -p udp ! --dport 53 -j V2RAY-TPROXY

        ip rule del fwmark 1 table 100 2>/dev/null || true
        ip rule add fwmark 1 table 100 2>/dev/null || true
        ip route add local 0.0.0.0/0 dev lo table 100 2>/dev/null || true

        # Forward and NAT
        iptables -A FORWARD -i "$AP_INTERFACE" -o "$UPLINK_INTERFACE" -j ACCEPT
        iptables -A FORWARD -i "$UPLINK_INTERFACE" -o "$AP_INTERFACE" -m state --state ESTABLISHED,RELATED -j ACCEPT
        iptables -t nat -A POSTROUTING -o "$UPLINK_INTERFACE" -j MASQUERADE

        # Remove bootstrap rules
        cleanup_bootstrap
        ;;

    *)
        echo "Invalid mode: $MODE"
        echo "Usage: $0 <fast|stealth|ghost>"
        exit 1
        ;;
esac

# 4. Cleanup Bootstrap Rules?
# Ideally we explicitly remove the general HTTP/HTTPS rules and only leave the VPN endpoint rules.
# But for now, keeping them allows re-keying/API polling.
# To be strictly secure, we should restrict API access to specific IPs.
# FUTURE IMPROVEMENT: Lock down bootstrap rules.

echo "Mode switch complete."
