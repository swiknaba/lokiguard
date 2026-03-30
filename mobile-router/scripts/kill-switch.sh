#!/bin/bash
set -e

# Base iptables rules for LokiGuard Mobile Router
# This establishes the "Secure by Default" kill switch
#
# IMPORTANT: We use custom chains (LOKIGUARD-*) instead of flushing the
# built-in chains. Docker manages its own chains (DOCKER, DOCKER-FORWARD,
# DOCKER-USER, etc.) and flushing them breaks Docker networking entirely.

AP_INTERFACE="${AP_INTERFACE:-wlan1}"
UPLINK_INTERFACE="${UPLINK_INTERFACE:-wlan0}"

# ── Create/flush our custom chains (safe — never touches Docker's chains) ────

for CHAIN in LOKIGUARD-INPUT LOKIGUARD-OUTPUT LOKIGUARD-FORWARD; do
    iptables -N "$CHAIN" 2>/dev/null || iptables -F "$CHAIN"
    ip6tables -N "$CHAIN" 2>/dev/null || ip6tables -F "$CHAIN" 2>/dev/null || true
done

# Flush only the mangle table (Docker doesn't use mangle)
iptables -t mangle -F

# ── Hook our custom chains into the built-in chains (idempotent) ─────────────

for ipt in iptables ip6tables; do
    # Remove existing jumps first (idempotent re-entry)
    $ipt -D INPUT -j LOKIGUARD-INPUT 2>/dev/null || true
    $ipt -D OUTPUT -j LOKIGUARD-OUTPUT 2>/dev/null || true
    $ipt -D FORWARD -j LOKIGUARD-FORWARD 2>/dev/null || true

    # Insert at the top so our rules are evaluated first
    $ipt -I INPUT 1 -j LOKIGUARD-INPUT 2>/dev/null || true
    $ipt -I OUTPUT 1 -j LOKIGUARD-OUTPUT 2>/dev/null || true
    $ipt -I FORWARD 1 -j LOKIGUARD-FORWARD 2>/dev/null || true

    # Set default policies to DROP (kill switch active)
    $ipt -P INPUT DROP 2>/dev/null || true
    $ipt -P FORWARD DROP 2>/dev/null || true
    $ipt -P OUTPUT DROP 2>/dev/null || true
done

# ==============================================================================
# INPUT CHAIN
# ==============================================================================

# Allow loopback
iptables -A LOKIGUARD-INPUT -i lo -j ACCEPT

# Allow established/related connections
iptables -A LOKIGUARD-INPUT -m state --state ESTABLISHED,RELATED -j ACCEPT

# Allow DNS (UDP/53) from local LAN (dnsmasq)
iptables -A LOKIGUARD-INPUT -i "$AP_INTERFACE" -p udp --dport 53 -j ACCEPT
iptables -A LOKIGUARD-INPUT -i "$AP_INTERFACE" -p tcp --dport 53 -j ACCEPT

# Allow DHCP (UDP/67,68) from local LAN
iptables -A LOKIGUARD-INPUT -i "$AP_INTERFACE" -p udp --dport 67 -j ACCEPT

# Allow DHCP renewals from Uplink (Hotel WiFi)
iptables -A LOKIGUARD-INPUT -i "$UPLINK_INTERFACE" -p udp --sport 67 --dport 68 -j ACCEPT

# Allow access to Web Dashboard (TCP/80) from LAN
iptables -A LOKIGUARD-INPUT -i "$AP_INTERFACE" -p tcp --dport 80 -j ACCEPT

# Allow dashboard from any interface (container might have different names)
iptables -A LOKIGUARD-INPUT -p tcp --dport 80 -j ACCEPT

# Allow SSH (TCP/22) for management
iptables -A LOKIGUARD-INPUT -p tcp --dport 22 -j ACCEPT

# Allow Docker bridge traffic (sidecar containers like Postgres)
# The router runs in network_mode:host; docker-proxy forwards
# 127.0.0.1:5432 → bridge:5432 via these interfaces.
iptables -A LOKIGUARD-INPUT -i docker0 -j ACCEPT
iptables -A LOKIGUARD-INPUT -i br-+ -j ACCEPT

# ==============================================================================
# OUTPUT CHAIN
# ==============================================================================

# Allow loopback
iptables -A LOKIGUARD-OUTPUT -o lo -j ACCEPT

# Allow established/related connections
iptables -A LOKIGUARD-OUTPUT -m state --state ESTABLISHED,RELATED -j ACCEPT

# Allow traffic to local LAN (responses to dashboard/DHCP/DNS/SSH)
iptables -A LOKIGUARD-OUTPUT -o "$AP_INTERFACE" -j ACCEPT

# Allow DHCP on Uplink
iptables -A LOKIGUARD-OUTPUT -o "$UPLINK_INTERFACE" -p udp --dport 67:68 -j ACCEPT

# Allow NTP sync (critical for VPN handshakes and SSL)
for ipt in iptables ip6tables; do
    $ipt -A LOKIGUARD-OUTPUT -o "$UPLINK_INTERFACE" -p udp --dport 123 -j ACCEPT 2>/dev/null || true
done

# Allow DNS (required for healthchecks and bootstrapping)
for ipt in iptables ip6tables; do
    $ipt -A LOKIGUARD-OUTPUT -o "$UPLINK_INTERFACE" -p udp --dport 53 -j ACCEPT 2>/dev/null || true
    $ipt -A LOKIGUARD-OUTPUT -o "$UPLINK_INTERFACE" -p tcp --dport 53 -j ACCEPT 2>/dev/null || true
done

# Allow HTTP/HTTPS and API (8080) out the uplink (speedtest, health checks, exit node node-info)
for ipt in iptables ip6tables; do
    $ipt -A LOKIGUARD-OUTPUT -o "$UPLINK_INTERFACE" -p tcp --dport 80 -j ACCEPT 2>/dev/null || true
    $ipt -A LOKIGUARD-OUTPUT -o "$UPLINK_INTERFACE" -p tcp --dport 443 -j ACCEPT 2>/dev/null || true
    $ipt -A LOKIGUARD-OUTPUT -o "$UPLINK_INTERFACE" -p tcp --dport 8080 -j ACCEPT 2>/dev/null || true
done

# Allow SSH responses on all interfaces (so headless management works via eth0 too)
iptables -A LOKIGUARD-OUTPUT -p tcp --sport 22 -j ACCEPT
ip6tables -A LOKIGUARD-OUTPUT -p tcp --sport 22 -j ACCEPT 2>/dev/null || true

# Allow Docker bridge traffic (docker-proxy → Postgres container)
iptables -A LOKIGUARD-OUTPUT -o docker0 -j ACCEPT
iptables -A LOKIGUARD-OUTPUT -o br-+ -j ACCEPT

# ==============================================================================
# FORWARD CHAIN
# ==============================================================================

# Drop everything by default (Kill Switch)
# Rules to allow VPN traffic will be added by switch-mode.sh

# Allow Docker bridge traffic (Postgres and other sidecar containers)
# The router runs in network_mode:host, so Docker DNAT forwards
# 127.0.0.1:5432 → bridge-IP:5432 via the FORWARD chain.
iptables -A LOKIGUARD-FORWARD -o docker0 -j ACCEPT
iptables -A LOKIGUARD-FORWARD -i docker0 -j ACCEPT
iptables -A LOKIGUARD-FORWARD -o br-+ -j ACCEPT
iptables -A LOKIGUARD-FORWARD -i br-+ -j ACCEPT

# ==============================================================================
# MANGLE CHAIN (MTU Blackhole Fixes)
# ==============================================================================

# Clamp TCP MSS to prevent PMTUD blackholes on restrictive hotel WiFi
iptables -t mangle -A FORWARD -p tcp --tcp-flags SYN,RST SYN -j TCPMSS --set-mss 1360
iptables -t mangle -A OUTPUT -p tcp --tcp-flags SYN,RST SYN -j TCPMSS --set-mss 1360

# ==============================================================================
# IPv6 KILL SWITCH (Prevent Leaks)
# ==============================================================================

# IPv6 is deliberately restricted to prevent bypassing the VPN tunnel (IPv6 leak).
# We only allow local loopback and established connections. Everything else is dropped.

ip6tables -A LOKIGUARD-INPUT -i lo -j ACCEPT 2>/dev/null || true
ip6tables -A LOKIGUARD-OUTPUT -o lo -j ACCEPT 2>/dev/null || true

ip6tables -A LOKIGUARD-INPUT -m state --state ESTABLISHED,RELATED -j ACCEPT 2>/dev/null || true
ip6tables -A LOKIGUARD-OUTPUT -m state --state ESTABLISHED,RELATED -j ACCEPT 2>/dev/null || true

echo "Kill switch enabled (LOKIGUARD-* chains). Docker chains preserved."
