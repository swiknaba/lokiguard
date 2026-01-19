# Traffic Routing System

## Description
Implement traffic routing on the mobile router to switch between Fast (WireGuard) and Stealth (V2Ray) modes based on user selection.

## Acceptance Criteria
- [x] Route all client traffic through selected VPN tunnel (Fast Mode implemented)
- [x] Implement iptables rules for traffic steering
- [x] Kill switch: block traffic if VPN is down
- [x] DNS leak prevention (via BOOTSTRAP chain management)
- [x] Mode switching via dashboard (Script created, helper updated)

## Technical Requirements

### Routing Modes
1. **Fast Mode**: Route all traffic through WireGuard tunnel
2. **Stealth Mode**: Route all traffic through V2Ray tunnel

### Kill Switch (Essential)
- Default policy: DROP all traffic
- Only allow traffic through active VPN interface
- Allow local network (192.168.4.0/24) for dashboard access

### DNS Leak Prevention
- Force DNS through VPN tunnel (1.1.1.1 or exit node DNS)
- Block direct DNS requests to upstream

## Implementation

### Mode Switch Script
```bash
#!/bin/bash
# switch-mode.sh <fast|stealth>

MODE=$1

# Kill switch: drop all by default
iptables -P OUTPUT DROP
iptables -P FORWARD DROP

# Allow loopback and local network
iptables -A OUTPUT -o lo -j ACCEPT
iptables -A OUTPUT -d 192.168.4.0/24 -j ACCEPT
iptables -A FORWARD -i wlan1 -o lo -j ACCEPT

case $MODE in
  fast)
    # Route through WireGuard
    iptables -A OUTPUT -o wg0 -j ACCEPT
    iptables -A FORWARD -i wlan1 -o wg0 -j ACCEPT
    ;;
  stealth)
    # Route through V2Ray (uses tun or proxy)
    iptables -A OUTPUT -o tun0 -j ACCEPT
    iptables -A FORWARD -i wlan1 -o tun0 -j ACCEPT
    ;;
esac

# Force DNS through VPN
iptables -t nat -A OUTPUT -p udp --dport 53 -j REDIRECT --to-port 5353
```

## Files to Create
- `mobile-router/scripts/switch-mode.sh`
- `mobile-router/scripts/kill-switch.sh`
- `mobile-router/config/iptables-base.rules`

## Dependencies
- Issue #003 (Mobile Router Docker Compose Setup)
- Issue #006 (WireGuard Client/Server Configuration)
- Issue #007 (V2Ray/VMess Stealth VPN Setup)

## Priority
High

## Labels
`enhancement`, `networking`, `routing`, `iptables`, `phase-2`
