#!/bin/bash
# enable-portal-mode.sh - Direct NAT without VPN (TEMPORARY)

echo "Enabling Portal Mode (Direct NAT)..."

# 1. Clear existing generic firewall rules
# We don't want to flush everything because we might lose basic protections
# But we need to override the DROP policy for forwarding
iptables -P FORWARD ACCEPT # Temporarily allow forwarding

# 2. Flush basic NAT rules (keeping other tables if needed)
# Actually, safest is to adding specific rules at top
iptables -t nat -A POSTROUTING -o wlan0 -j MASQUERADE

# 3. Allow Forwarding from LAN to WAN
iptables -A FORWARD -i wlan1 -o wlan0 -j ACCEPT
iptables -A FORWARD -i wlan0 -o wlan1 -m state --state ESTABLISHED,RELATED -j ACCEPT

# 4. Ensure clients can resolve DNS (direct to upstream or loopback)
# If using dnsmasq on Pi (loopback), we need to ensure Pi can reach upstream DNS 
# This is usually allowed by OUTPUT rules, but if OUTPUT is DROP, we need to open it.
iptables -A OUTPUT -o wlan0 -j ACCEPT # Allow all outgoing from Pi to detect/resolve

echo "Portal mode enabled. WARNING: Traffic is unencrypted."
