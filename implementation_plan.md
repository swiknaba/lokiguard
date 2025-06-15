# LokiGuard - Implementation Plan

## Overview

A dual-WiFi portable Raspberry Pi router that creates secure tunnels through self-hosted exit nodes using WireGuard (fast) and V2Ray/VMess (stealth) protocols.

**User Experience**: Connect to hotel WiFi via cable or WiFi, then broadcast a secure WiFi network that tunnels all traffic through your own exit nodes.

## Architecture Overview

### Components
1. **Exit Nodes** (Home + Cloud VPS): Run WireGuard server, V2Ray server, and API endpoints
2. **Mobile Router** (Raspberry Pi): Single container with hotspot, VPN clients, web dashboard, and routing logic

### Technology Stack
- **OS**: Alpine Linux (all nodes)
- **Orchestration**: Docker Compose (all nodes)
- **Mobile Router Backend**: Ruby with Kirei Framework
- **Mobile Router Frontend**: Plain HTML/JavaScript
- **VPN Protocols**: WireGuard (fast), V2Ray/VMess (stealth)

## Detailed Architecture

### WiFi Setup on Mobile Router
- **wlan0**: Connects to hotel/public WiFi or ethernet for internet access
- **wlan1**: Broadcasts single SSID "LokiGuard-WiFi"
- **Mode Selection**: Users switch between Fast/Stealth via web dashboard (192.168.4.1:8080)

### Network Flow
```
[Hotel WiFi] → [wlan0] → [Raspberry Pi] → [VPN Tunnel] → [Exit Node] → [Internet]
                            ↓
[Client Devices] → [wlan1] → [Same VPN Tunnel]
```

## Exit Node Implementation

### Services (Docker Compose)
```yaml
# docker-compose.yml for exit nodes
services:
  wireguard-server:
    # WireGuard VPN server on port 51820/udp

  v2ray-server:
    # VMess server on port 443/tcp (TLS) and 8443/udp

  api-controller:
    # Ruby API for health checks, key exchange
    # Endpoints: /healthz, /public-key, /node-info

  nginx:
    # Reverse proxy for HTTPS termination
```

### Key Features
- **Health Check**: `/healthz` endpoint returns 204 OK
- **Key Exchange**: `/public-key` endpoint serves WireGuard public key
- **Auto-restart**: All containers with `restart: always`
- **Firewall**: Only expose VPN ports (51820, 443, 8443) and SSH

## Mobile Router Implementation

### Single Container Architecture
```yaml
# docker-compose.yml for mobile router
services:
  lokiguard-router:
    # Monolithic container containing:
    # - hostapd (WiFi hotspot)
    # - dnsmasq (DHCP/DNS)
    # - wpa_supplicant (upstream WiFi)
    # - wireguard-client
    # - v2ray-client
    # - iptables (NAT + kill switch)
    # - Ruby web dashboard
    # - routing logic
```

### Key Services Inside Container
1. **Network Services**:
   - `hostapd`: Broadcasts "LokiGuard-WiFi"
   - `dnsmasq`: DHCP (192.168.4.2-192.168.4.100), DNS (1.1.1.1)
   - `wpa_supplicant`: Connects to hotel WiFi

2. **VPN Clients**:
   - `wireguard-client`: Fast tunnel
   - `v2ray-client`: Stealth tunnel (VMess over TLS/UDP)

3. **Web Dashboard** (Ruby + Kirei Framework):
   - **URL**: http://192.168.4.1:8080
   - **Auth**: Hardcoded password (for now)
   - **Features**: Mode selection, status display, manual reconnect

4. **Routing Logic**:
   - User selects Fast or Stealth mode via dashboard
   - `iptables` rules route traffic through selected tunnel
   - Kill switch: Drop traffic if VPN is down

## APIs and Communication

### Exit Node API Endpoints
```ruby
# /healthz - Health check
GET /healthz
Response: 204 No Content

# /public-key - WireGuard public key
GET /public-key
Response: { "public_key": "...", "endpoint": "ip:port" }

# /node-info - Node metadata
GET /node-info
Response: { "name": "home-node", "location": "US", "protocols": ["wireguard", "v2ray"] }
```

### Mobile Router API Discovery
- Mobile router polls known exit nodes periodically
- Fetches public keys and connection info
- Updates VPN configurations dynamically

## Captive Portal Handling

### Proxy Strategy
1. Mobile router detects captive portal on upstream connection
2. Dashboard shows "Complete Hotel Login" button
3. Clicking opens proxied captive portal page
4. User completes login through LokiGuard interface
5. Mobile router forwards authentication to hotel network

### Implementation
- Detect captive portal: HTTP requests get redirected (3xx status)
- Proxy captive portal content through Ruby web app
- Forward POST/GET requests from mobile router to hotel portal

## Security Measures

### Mobile Router
- **DNS**: Force 1.1.1.1 or DNS-over-HTTPS
- **Kill Switch**: `iptables` drops traffic if VPN down
- **Dashboard**: Bind to LAN only (192.168.4.1)

### Exit Nodes
- **Firewall**: Only allow VPN, SSH, HTTP API ports
- **SSH**: Key-based auth only, non-default port
- **IP Forwarding**: Enable for VPN traffic
- **NAT**: Route VPN traffic to internet

## Deployment Process

### Exit Node Setup
1. **Home Node**: Run on local server/Raspberry Pi
   ```bash
   # Install Docker & Docker Compose
   git clone lokiguard-exit-node
   cd lokiguard-exit-node
   docker-compose up -d
   ```

2. **Cloud Node**: Deploy on VPS (AWS, DigitalOcean, etc.)
   ```bash
   # Same process as home node
   # Configure firewall rules for cloud provider
   ```

### Mobile Router Setup
1. **Hardware**: Raspberry Pi + USB WiFi dongle (if needed)
2. **OS**: Flash Alpine Linux
3. **Install**:
   ```bash
   # Install Docker
   git clone lokiguard-mobile-router
   cd lokiguard-mobile-router
   docker-compose up -d
   # Enable systemd service for auto-start
   ```

## Development Roadmap

### Phase 1: Core Infrastructure
1. **Exit Node Docker Compose** with WireGuard + V2Ray servers
2. **Mobile Router Docker Compose** with basic networking
3. **Ruby API endpoints** for health checks and key exchange
4. **Basic web dashboard** for mode selection

### Phase 2: VPN Integration
1. **WireGuard client/server** configuration
2. **V2Ray/VMess** setup with TLS and UDP variants
3. **Automatic key exchange** between nodes and router
4. **Traffic routing** based on selected mode

### Phase 3: User Experience
1. **Captive portal proxy** implementation
2. **Auto-failover** logic with health checks
3. **Status dashboard** with real-time connection info
4. **Kill switch** and security hardening

### Phase 4: Polish & Reliability
1. **Automatic updates** for Docker images
2. **Logging and monitoring**
3. **LED/OLED status** indicators (optional)
4. **Performance optimizations**

## File Structure
```
lokiguard/
├── exit-node/
│   ├── docker-compose.yml
│   ├── wireguard/
│   ├── v2ray/
│   └── api-controller/ (Ruby app)
├── mobile-router/
│   ├── docker-compose.yml
│   ├── Dockerfile
│   ├── config/
│   └── web-dashboard/ (Ruby app)
└── docs/
    ├── setup-guide.md
    └── troubleshooting.md
```

## Configuration Examples

### Exit Node Environment
```env
# .env for exit node
WIREGUARD_PORT=51820
V2RAY_PORT=443
V2RAY_UDP_PORT=8443
NODE_NAME=home-node
NODE_LOCATION=US
```

### Mobile Router Environment
```env
# .env for mobile router
WIFI_SSID=LokiGuard-WiFi
WIFI_PASSWORD=change-me-to-a-strong-password
DASHBOARD_PASSWORD=admin123
EXIT_NODES=https://home.example.com,https://cloud.example.com
```
