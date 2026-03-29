# LokiGuard - Implementation Plan

## Overview

A dual-WiFi portable Raspberry Pi router that creates secure tunnels through self-hosted exit nodes using WireGuard (fast) and V2Ray/VMess (stealth) protocols.

**User Experience**: Connect to hotel WiFi via cable or WiFi, then broadcast a secure WiFi network that tunnels all traffic through your own exit nodes.

## Goals & Non-Goals

### Goals
- **Secure all client traffic** on untrusted WiFi (hotels, airports, cafés)
- **Resist censorship** and VPN blocking with stealth protocols
- **Require no VPN apps** on client devices - connect to WiFi and go
- **Usable by families** and non-technical users
- **Support redundancy** and high availability with automatic failover
- **Fully containerized** and reproducible deployments
- **One-command recovery** - assume users will reboot instead of debug

### Non-Goals
- Compete with mass-market consumer VPNs (NordVPN, ExpressVPN, etc.)
- Hide usage from state-level adversaries with physical access
- Provide anonymity beyond normal VPN threat models
- Support complex multi-tenant configurations

## Design Principles

### Engineering Priorities
1. **Stability over cleverness** - simple, reliable code beats clever optimizations
2. **Safe defaults everywhere** - secure by default, no configuration needed
3. **One-command recovery** - `docker compose restart` fixes most issues (:warning: use `docker compose` which is the new syntax)
4. **Clear observability** - status, logs, and metrics easily accessible

### Product Priorities
- Make "secure by default" invisible to users
- Reduce configuration to **choices, not settings**
- Assume users will reboot instead of debug
- Design for hostile networks from day one

## Target Users

### Primary Users
- **Privacy-conscious professionals** traveling frequently
- **Digital nomads and travelers** working from hotels/cafés
- **Expats in censored/surveilled regions** (e.g., working abroad in China, Russia)
- **Families wanting "safe WiFi everywhere"** - parents protecting family devices
- **Raspberry Pi / self-hosting enthusiasts** who want control

### Market Reality
- Niche but highly motivated users
- Estimated realistic reach: ~70k–350k globally
- Users value: Control, Reliability, Simplicity over flashy features

## Architecture Overview

### Components
1. **Exit Nodes** (Home + Cloud VPS): Run 4 containers - WireGuard server, V2Ray server, SSH bastion, and API controller
2. **Mobile Router** (Raspberry Pi): Single monolithic container with hotspot, VPN clients, web dashboard, and routing logic

### Technology Stack
- **OS**: Alpine Linux (all nodes)
- **Orchestration**: Docker Compose (all nodes)
- **Mobile Router Backend**: Ruby with Kirei Framework
- **Mobile Router Frontend**: Plain HTML/JavaScript
- **VPN Protocols**: WireGuard (fast), V2Ray/VMess (stealth)

## Detailed Architecture

### WiFi Setup on Mobile Router
- **wlan0**: Connects to hotel/public WiFi or ethernet for internet access
- **wlan1**: Broadcasts single SSID "lokiguard"
- **Mode Selection**: Users switch between Fast/Stealth via web dashboard (192.168.4.1:8080)

### Network Flow
```
[Hotel WiFi] → [wlan0] → [Raspberry Pi] → [VPN Tunnel] → [Exit Node] → [Internet]
                            ↓
[Client Devices] → [wlan1] → [Same VPN Tunnel]
```

## Exit Node Implementation

### Services (4 Docker Containers)
```yaml
# docker-compose.yml for exit nodes
services:
  wireguard-server:
    # WireGuard VPN server on port 51820/udp
    # High-speed, low-latency Layer 3 routing

  v2ray-server:
    # VMess server on port 443/tcp (TLS) and 8443/udp (mKCP)
    # Stealth mode: TLS/WebSocket/QUIC capable
    # Censorship-resistant with obfuscation

  bastion-ssh:
    # SSH jump host for secure management
    # Key-based auth only, non-default port (2222)
    # Used for emergency access and maintenance

  api-controller:
    # Ruby API for health checks, key exchange, metrics
    # Endpoints: /healthz, /public-key, /node-info
    # Optional nginx reverse proxy for HTTPS termination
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
   - `hostapd`: Broadcasts "lokiguard"
   - `dnsmasq`: DHCP (192.168.4.2-192.168.4.100), DNS (9.9.9.9)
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
Response: { "name": "home-node", "location": "DE", "protocols": ["wireguard", "v2ray"] }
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
- **DNS**: Force 9.9.9.9 or DNS-over-HTTPS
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

### Phase 5: Refactoring Speedtest & Fixing VPN Bugs (Current)

**1. Fix VPN Routing Bugs (`switch-mode.sh`)**
- **Duplicate Rules**: `switch-mode.sh` does not automatically flush the `nat` table between switches. If run multiple times, duplicate `REDIRECT` rules break local DNS.
  - **Fix**: Make `switch-mode.sh` explicitly execute `kill-switch.sh` as its very first action.
- **Incorrect V2Ray IP**: The new `dokodemo-door` added `9.9.9.9` to `config.json`. The `grep | head -1` command fetches this IP instead of the V2Ray server IP, causing the kill switch to block the V2Ray tunnel.
  - **Fix**: Change extraction to `grep -o '"address": *"[^"]*"' | tail -1 | cut -d'"' -f4` to properly extract the V2Ray server's IP address.
- **Local DNS Leak**: Local Pi queries bypassed the V2Ray DNS redirect because of a rule specifically accepting UDP 53 out `wlan0`.
  - **Fix**: Remove `iptables -t nat -A OUTPUT -o wlan0 -p udp --dport 53 -j ACCEPT` from stealth mode.

**2. Refactor Speedtest to Ruby (`speedtest.rb`)**
- Delete `scripts/speedtest.sh`.
- Execute `curl` and `ping` directly using backticks within `services/speedtest.rb`.
- Use `curl -w "{...}"` to output JSON directly from the curl command for immediate parsing.
- Use Ruby Regex to parse Ping outputs (latency, packet loss).
- Format and push to the ring buffer fully within the Ruby service boundary.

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
NODE_LOCATION=EU
```

### Mobile Router Environment
```env
# .env for mobile router
WIFI_SSID=lokiguard
WIFI_PASSWORD=change-me-to-a-strong-password
EXIT_NODES=https://home.example.com,https://cloud.example.com
```

## Open Questions (Decisions Needed)

### Architecture & Infrastructure
1. **Home Network**: Static IP vs Dynamic IP with DDNS service? (Affects home exit node reliability)
2. **WireGuard Topology**: Point-to-point (hotspot → each exit node) vs mesh (exit nodes can talk to each other)?
3. **V2Ray Transport**: WebSocket+TLS (port 443) vs gRPC vs QUIC? (Detectability/performance tradeoffs)
4. **DNS Choice**: Cloudflare (1.1.1.1), Quad9 (9.9.9.9), or full DNS-over-HTTPS via cloudflared?

### Security & Operations
5. **Secrets Management**: Manual setup? Ansible? Shared git-crypt repo for configs?
6. **Update Strategy**: Manual Docker image pulls? Watchtower auto-updates? Scheduled maintenance windows?
7. **Monitoring/Alerting**: Push notifications for tunnel failures? Where? (Telegram, Email, local LED only?)

### UX & Web Dashboard
8. **Dashboard Auth**: Password-protected or open since local-only? (Consider malicious SSID connections)
9. **Dashboard Capabilities**: Status only? Change exit nodes? Change WiFi creds? Reboot? Full config editing?
10. **Physical Interface**: OLED display or LED indicators? What info to show?

### Hardware
11. **Raspberry Pi Model**: Pi 4 (2GB/4GB/8GB RAM?) vs Pi 5?
12. **WiFi Adapters**: Specific chipset recommendations for reliable hostapd AP mode?
13. **Power Considerations**: Battery pack (needs watchdog/shutdown logic) vs always plugged in?
14. **Client Network Ranges**: Same subnet for all clients, or separate per mode (e.g., 192.168.50.x for Fast, 192.168.51.x for Stealth)?

## Hardware Recommendations

### Raspberry Pi
- **Recommended**: Raspberry Pi 4 (4GB RAM) or Raspberry Pi 5
- **Minimum**: Raspberry Pi 4 (2GB RAM)
- **Storage**: High-endurance microSD card (32GB+) or USB SSD

### WiFi Adapters (for dual-WiFi)
- Must support **AP mode** (hostapd) and **client mode** (wpa_supplicant)
- Recommended chipsets: **RTL8812AU**, **MT7612U** (5GHz + 2.4GHz)
- Avoid Realtek RTL8188 (driver issues with AP mode)

### Power
- **Travel**: 10,000+ mAh power bank with USB-C PD
- **Stationary**: Official Raspberry Pi power supply

## Long-Term Extensions

### Future Enhancements
- **Prebuilt SD Card Images**: Flash and go, no Docker knowledge needed
- **Hosted Config Generator**: Web UI to generate configuration files
- **Optional Paid Managed Exit Nodes**: For users who don't want to self-host
- **Enterprise/Journalist Edition**: Enhanced security features, panic button, tamper detection
- **Multi-device Mesh**: Multiple mobile routers sharing exit node pool
- **CDN Fronting**: Route V2Ray through Cloudflare/Azure for additional obfuscation

### Panic Endpoint (Optional Security Feature)
- Instantly disable WiFi + VPN with single button/endpoint
- Clear sensitive keys from memory
- Useful for high-risk situations
