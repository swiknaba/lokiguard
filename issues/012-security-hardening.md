# Security Hardening and Kill Switch

## Description
Implement essential security features: kill switch, DNS leak prevention, and basic firewall rules.

## Acceptance Criteria
- [ ] Kill switch: block all traffic if VPN is down
- [ ] DNS leak prevention: force DNS through VPN
- [ ] Basic firewall rules for exit nodes
- [ ] SSH hardening on exit nodes

## Kill Switch Implementation

### Mobile Router iptables
```bash
#!/bin/bash
# kill-switch.sh - Block traffic if VPN is down

# Default policy: DROP everything
iptables -P INPUT DROP
iptables -P FORWARD DROP
iptables -P OUTPUT DROP

# Allow loopback
iptables -A INPUT -i lo -j ACCEPT
iptables -A OUTPUT -o lo -j ACCEPT

# Allow local network (for dashboard access)
iptables -A INPUT -s 192.168.4.0/24 -j ACCEPT
iptables -A OUTPUT -d 192.168.4.0/24 -j ACCEPT

# Allow established connections
iptables -A INPUT -m state --state ESTABLISHED,RELATED -j ACCEPT
iptables -A OUTPUT -m state --state ESTABLISHED,RELATED -j ACCEPT

# Allow VPN traffic only
iptables -A OUTPUT -o wg0 -j ACCEPT      # WireGuard
iptables -A OUTPUT -o tun0 -j ACCEPT     # V2Ray tun

# Forward client traffic through VPN only
iptables -A FORWARD -i wlan1 -o wg0 -j ACCEPT
iptables -A FORWARD -i wlan1 -o tun0 -j ACCEPT
iptables -A FORWARD -i wg0 -o wlan1 -m state --state ESTABLISHED,RELATED -j ACCEPT
iptables -A FORWARD -i tun0 -o wlan1 -m state --state ESTABLISHED,RELATED -j ACCEPT
```

## DNS Leak Prevention

```bash
#!/bin/bash
# dns-leak-prevention.sh

# Force all DNS through VPN (use exit node or 1.1.1.1)
iptables -t nat -A PREROUTING -i wlan1 -p udp --dport 53 -j DNAT --to 10.66.66.1:53
iptables -t nat -A PREROUTING -i wlan1 -p tcp --dport 53 -j DNAT --to 10.66.66.1:53

# Block direct DNS to common public resolvers
iptables -A FORWARD -p udp --dport 53 -d 8.8.8.8 -j DROP
iptables -A FORWARD -p udp --dport 53 -d 8.8.4.4 -j DROP
```

## Exit Node Firewall

```bash
#!/bin/bash
# exit-node-firewall.sh

# Default: drop everything
iptables -P INPUT DROP
iptables -P FORWARD ACCEPT  # For VPN routing

# Allow loopback
iptables -A INPUT -i lo -j ACCEPT

# Allow established connections
iptables -A INPUT -m state --state ESTABLISHED,RELATED -j ACCEPT

# Allow WireGuard
iptables -A INPUT -p udp --dport 51820 -j ACCEPT

# Allow V2Ray
iptables -A INPUT -p tcp --dport 443 -j ACCEPT

# Allow SSH (custom port)
iptables -A INPUT -p tcp --dport 2222 -j ACCEPT

# Allow API
iptables -A INPUT -p tcp --dport 8080 -j ACCEPT

# Enable NAT for VPN traffic
iptables -t nat -A POSTROUTING -o eth0 -j MASQUERADE
```

## SSH Hardening (Exit Nodes)

```
# /etc/ssh/sshd_config
Port 2222
PermitRootLogin no
PasswordAuthentication no
PubkeyAuthentication yes
MaxAuthTries 3
```

## Files to Create
- `mobile-router/scripts/kill-switch.sh`
- `mobile-router/scripts/dns-leak-prevention.sh`
- `exit-node/scripts/firewall.sh`
- `exit-node/bastion-ssh/sshd_config`

## Future Enhancements (Not v1)
- Intrusion detection
- Security audit logging
- Rate limiting
- Fail2ban integration

## Dependencies
- Issue #003 (Mobile Router Docker Compose Setup)
- Issue #008 (Traffic Routing System)

## Priority
High

## Labels
`security`, `hardening`, `kill-switch`, `dns`, `phase-3`
