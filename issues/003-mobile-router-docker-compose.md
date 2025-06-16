# Mobile Router Docker Compose Setup

## Description
Create Docker Compose configuration for the mobile router with a monolithic container containing all networking services, VPN clients, and web dashboard.

## Acceptance Criteria
- [ ] Create `docker-compose.yml` for mobile router
- [ ] Create main `Dockerfile` with Alpine Linux base
- [ ] Install and configure hostapd for WiFi hotspot
- [ ] Install and configure dnsmasq for DHCP/DNS
- [ ] Install and configure wpa_supplicant for upstream WiFi
- [ ] Install WireGuard and V2Ray clients
- [ ] Set up iptables for NAT and routing
- [ ] Configure container with network privileges
- [ ] Mount necessary host directories for network access

## Technical Requirements

### Base Container
- Alpine Linux latest
- Network privileged mode
- Host network access for WiFi interfaces
- Persistent volumes for configuration

### Network Services
- `hostapd`: Broadcast "LokiGuard-WiFi" on wlan1
- `dnsmasq`: DHCP (192.168.4.2-192.168.4.100), DNS (1.1.1.1)
- `wpa_supplicant`: Connect to hotel WiFi on wlan0
- `iptables`: NAT rules and traffic routing

### VPN Clients
- WireGuard client for fast tunnels
- V2Ray client for stealth tunnels
- Dynamic configuration based on API calls

### Ruby Web Dashboard
- Kirei framework
- Listen on 192.168.4.1:8080
- Basic authentication
- Configuration interface

## Files to Create
- `mobile-router/docker-compose.yml`
- `mobile-router/Dockerfile`
- `mobile-router/config/hostapd.conf`
- `mobile-router/config/dnsmasq.conf`
- `mobile-router/scripts/start.sh` (container entrypoint)
- `mobile-router/web-dashboard/Gemfile`
- `mobile-router/web-dashboard/app.rb` (basic structure)

## Dependencies
- Issue #001 (Project Structure Setup)

## Priority
High

## Labels
`enhancement`, `docker`, `networking`, `raspberry-pi`, `phase-1`
