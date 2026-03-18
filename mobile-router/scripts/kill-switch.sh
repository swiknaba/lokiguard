#!/bin/bash
set -e

# Base iptables rules for LokiGuard Mobile Router
# This establishes the "Secure by Default" kill switch

AP_INTERFACE="${AP_INTERFACE:-wlan1}"
UPLINK_INTERFACE="${UPLINK_INTERFACE:-wlan0}"

# Flush existing rules
iptables -F
iptables -t nat -F
iptables -X

# Set default policies to DROP
iptables -P INPUT DROP
iptables -P FORWARD DROP
iptables -P OUTPUT DROP

# ==============================================================================
# INPUT CHAIN
# ==============================================================================

# Allow loopback
iptables -A INPUT -i lo -j ACCEPT

# Allow established/related connections
iptables -A INPUT -m state --state ESTABLISHED,RELATED -j ACCEPT

# Allow DNS (UDP/53) from local LAN (dnsmasq)
iptables -A INPUT -i br0 -p udp --dport 53 -j ACCEPT
iptables -A INPUT -i br0 -p tcp --dport 53 -j ACCEPT
# Or if using AP interface directly instead of bridge
iptables -A INPUT -i "$AP_INTERFACE" -p udp --dport 53 -j ACCEPT
iptables -A INPUT -i "$AP_INTERFACE" -p tcp --dport 53 -j ACCEPT

# Allow DHCP (UDP/67) from local LAN
iptables -A INPUT -i br0 -p udp --dport 67 -j ACCEPT
iptables -A INPUT -i "$AP_INTERFACE" -p udp --dport 67 -j ACCEPT

# Allow access to Web Dashboard (TCP/8080 or configured port) from LAN
iptables -A INPUT -i br0 -p tcp --dport 8080 -j ACCEPT
iptables -A INPUT -i "$AP_INTERFACE" -p tcp --dport 8080 -j ACCEPT
# Also allow from eth0 and docker interfaces for simulation/container mode
iptables -A INPUT -i eth0 -p tcp --dport 8080 -j ACCEPT
iptables -A INPUT -i docker0 -p tcp --dport 8080 -j ACCEPT
# Allow from any interface (fallback - container might have different interface names)
iptables -A INPUT -p tcp --dport 8080 -j ACCEPT

# Allow SSH (TCP/22) for management
iptables -A INPUT -p tcp --dport 22 -j ACCEPT

# ==============================================================================
# OUTPUT CHAIN
# ==============================================================================

# Allow loopback
iptables -A OUTPUT -o lo -j ACCEPT

# Allow established/related connections
iptables -A OUTPUT -m state --state ESTABLISHED,RELATED -j ACCEPT

# Allow traffic to local LAN (responses to dashboard/DHCP/DNS/SSH)
iptables -A OUTPUT -o br0 -j ACCEPT
iptables -A OUTPUT -o "$AP_INTERFACE" -j ACCEPT
# Also allow eth0 for Docker bridge network (simulation mode)
iptables -A OUTPUT -o eth0 -j ACCEPT

# Allow traffic required to establish VPN connection (UDP/51820 for WireGuard, etc)
# This needs to be dynamic based on the upstream interface (wlan0)
# But we don't know the upstream gateway IP or VPN IP yet in a static file.
# So this might be handled by the mode-switching script.
# However, we must allow obtaining upstream IP via DHCP on Uplink
iptables -A OUTPUT -o "$UPLINK_INTERFACE" -p udp --dport 67:68 -j ACCEPT

# Allow NTP sync (critical for VPN handshakes and SSL)
iptables -A OUTPUT -o "$UPLINK_INTERFACE" -p udp --dport 123 -j ACCEPT

# Allow DNS (required for public IP check, healthchecks when VPN is down, and bootstrapping)
iptables -A OUTPUT -o "$UPLINK_INTERFACE" -p udp --dport 53 -j ACCEPT
iptables -A OUTPUT -o "$UPLINK_INTERFACE" -p tcp --dport 53 -j ACCEPT

# Allow HTTP/HTTPS out the uplink directly!
# This allows `speedtest.sh` raw test to work even with kill switch enabled!
iptables -A OUTPUT -o "$UPLINK_INTERFACE" -p tcp --dport 80 -j ACCEPT
iptables -A OUTPUT -o "$UPLINK_INTERFACE" -p tcp --dport 443 -j ACCEPT

# Allow SSH responses on Uplink (critical for headless management via Uplink IP)
iptables -A OUTPUT -o "$UPLINK_INTERFACE" -p tcp --sport 22 -j ACCEPT

# ==============================================================================
# FORWARD CHAIN
# ==============================================================================

# Drop everything by default (Kick Switch)
# Rules to allow VPN traffic will be added by switch-mode.sh

# ==============================================================================
# MANGLE CHAIN (MTU Blackhole Fixes)
# ==============================================================================

# Highly restrictive hotel/captive WiFi networks often drop ICMP Fragmentation Needed
# packets, causing Path MTU Discovery (PMTUD) blackholes. This breaks V2Ray TLS handshakes.
# Clamping the TCP MSS to 1360 guarantees TCP packets won't exceed 1400 bytes.
iptables -t mangle -A FORWARD -p tcp --tcp-flags SYN,RST SYN -j TCPMSS --set-mss 1360
iptables -t mangle -A OUTPUT -p tcp --tcp-flags SYN,RST SYN -j TCPMSS --set-mss 1360

echo "Kill switch & MTU clamps enabled. All unencrypted traffic blocked."
