# LokiGuard

A portable Raspberry Pi-based VPN router that creates secure tunnels through self-hosted exit nodes using WireGuard (fast) and V2Ray/VMess (stealth) protocols.

## Overview

**User Experience**: Connect to hotel/public WiFi, then broadcast a secure WiFi network that tunnels all traffic through your own exit nodes. No VPN apps needed on client devices.

```mermaid
flowchart LR
    Clients["📱 Client Devices"] -- "Secure WiFi (wlan1)" --> Router["🛡️ Mobile Router"]
    Untrusted["🌐 Hotel / Public WiFi"] -. "Internet Access (wlan0)" .-> Router

    Router == "🔒 Encrypted VPN Tunnel" === ExitNode["☁️ Exit Node"]

    ExitNode -- "Clean / Anonymized Traffic" --> Internet((Internet))
```

*For more details on the architecture and data flow, including the Cloudflare and Hetzner infrastructure, see the **[System Design Document](DESIGN.md)**.*

## Features

- 🔒 **Secure by Default**: All traffic encrypted through VPN tunnels
- 🚀 **Three VPN Modes**: Fast (WireGuard), Stealth (V2Ray/VMess), and Ghost (Xray VLESS-XTLS-Reality)
- 🌐 **Captive Portal Support**: Handle hotel WiFi login pages
- 🔄 **Automatic Failover**: Switch to backup exit nodes on failure
- 🛡️ **Kill Switch**: Block all traffic if VPN disconnects
- 📱 **Web Dashboard**: Simple configuration at lokiguard.local
- 🏠 **Self-Hosted**: Full control over your exit nodes

## Usage

### 1. Connect to LokiGuard WiFi

| Setting  | Value               |
|----------|---------------------|
| SSID     | `lokiguard`         |
| Password | `change-me-to-a-strong-password`  |

### 2. Open the Dashboard

Navigate to **<http://lokiguard.local>** (or http://192.168.4.1) from any device connected to the LokiGuard WiFi.

### 3. Choose a VPN Mode

| Mode               | Protocol          | Best For                                             |
|--------------------|-------------------|------------------------------------------------------|
| **Fast**           | WireGuard (UDP)   | Maximum speed, low latency. Use when VPNs aren't blocked. |
| **Stealth**        | V2Ray/VMess (TLS) | Bypasses VPN blocks and deep packet inspection. Looks like normal HTTPS traffic. |
| **Ghost**          | VLESS-XTLS-Reality| Ultra-stealthy, high-speed tunnel disguised as traffic to major cover sites (e.g., Slack, WhatsApp, Teams, Discord). Features probe resistance. |

Tap **Fast**, **Stealth**, or **Ghost** on the dashboard. The status will show "connecting" → "connected" with the exit node's public IP.

### 4. Connecting to a New WiFi (Hotel / Travel)

The Pi connects to the upstream (hotel/public) WiFi via `wlan0`.

**The recommended way to join a new network is via the Web Dashboard:**

1. **Power on the Pi** and connect your phone to the `lokiguard` WiFi
2. Open the dashboard at **<http://lokiguard.local>**
3. Navigate to the **📶 WiFi** tab.
4. Select the target network from the scan list, enter the password if required, and click **Connect**.
5. The router will automatically establish the connection and route traffic through your chosen VPN tunnel.

> ⚠️ **Important**: Modifying network config files or using SSH to connect manually on the Linux system is heavily discouraged. Doing so may break the dashboard's state, interrupt captive portal detection, or cause connectivity conflicts.

---
<details>
<summary>🛠️ Advanced Fallback: Manual Connection via NetworkManager</summary>

Only use this if the web UI is completely inaccessible.

**Connect by SSID:**
```bash
# With password
sudo nmcli device wifi connect "Hotel-WiFi" password "thepassword" ifname wlan0

# Open network (no password)
sudo nmcli device wifi connect "Hotel-Lobby" ifname wlan0
```

**Connect by BSSID** (useful when the SSID has special characters or you can't type it):
```bash
# First, scan for available networks
sudo nmcli device wifi list ifname wlan0

# Connect using the BSSID (MAC address) from the scan results
sudo nmcli device wifi connect 70:5D:CC:A7:9B:E0 ifname wlan0
```

**List saved networks:**
```bash
nmcli connection show
```

**Remove a saved network:**
```bash
sudo nmcli connection delete "Hotel-WiFi"
```

> **Note:** All connections added via `nmcli` are **permanent** — they are stored in `/etc/NetworkManager/system-connections/` and persist across reboots. The Pi will automatically connect to known networks on startup.
</details>

## Quick Start

### Exit Node (VPS or Home Server)

> ℹ️ **Infrastructure Note**: The core infrastructure for the Hetzner exit node (Traefik, Cloudflare mTLS, SSH Bastion, etc.) is managed separately in the [swiknaba/infrastructure](https://github.com/swiknaba/infrastructure) repository. This repository only manages the dynamic VPN containers (WireGuard/V2Ray) and the backend API that attaches to the core Traefik network.

```bash
git clone https://github.com/swiknaba/lokiguard.git
cd lokiguard/exit-node
cp .env.example .env
# Edit .env with your settings
docker compose up -d
```

### Mobile Router (Raspberry Pi)

```bash
git clone https://github.com/swiknaba/lokiguard.git
cd lokiguard/mobile-router
cp .env.example .env
# Edit .env with your settings
docker compose up -d
```

Then connect to "lokiguard" and access the dashboard at <http://lokiguard.local>

### Build with Version Information

The version shown in the dashboard and API is generated by `scripts/getversion.sh` in `${tag}-${hash}` format (e.g. `v0.1.0-a63c10d`). The build and deploy scripts use this automatically.

```bash
# Check the current version
./scripts/getversion.sh

# Build (version is injected automatically)
./scripts/build-mobile-router.sh

# Deploy exit node (version is injected automatically)
./scripts/deploy-exit-node.sh
```

If no git tags exist, the version falls back to `unknown-${hash}`.

### Testing V2Ray (Desktop Client)

You can test the V2Ray stealth tunnel directly from your laptop using a VMess-compatible client (e.g. ShadowRocket, V2RayXS).

**Option A: Subscription URL (recommended)**

Add your deployment's subscription URL to your client — it auto-updates whenever credentials change. Replace `exit.example.com` below with a domain you control:

```
https://exit.example.com/api/subscribe
```

**Manual fallback:** If your client doesn't support subscriptions, fetch the current UUID and WebSocket path:

```bash
curl -s https://exit.example.com/api/node-info | python3 -m json.tool
```

Configure a VMess connection with: `host=exit.example.com`, `port=443`, `tls=true`, `network=ws`, and the UUID + path from above.

### Ghost Mode: VLESS-XTLS-Reality

Ghost Mode uses VLESS with the XTLS Vision flow and Reality security. The traffic is disguised as communication with trusted cover sites (such as Slack, WhatsApp, Teams, and Discord) to prevent blocking.

To support multiple cover-site SNIs while maintaining absolute resistance to active probing (where censors connect directly to the exit node's IP to verify if the certificate returned matches the requested Host SNI), the exit node uses Traefik's TCP passthrough.

* **Traefik Routing**: Traefik intercepts incoming TCP traffic on port `443` and inspects the TLS Client Hello SNI without terminating TLS. It routes each cover site to a dedicated local port inside the Xray container:
  * `web.whatsapp.com` $\rightarrow$ Port `10444`
  * `teams.live.com` $\rightarrow$ Port `10445`
  * `slack.com` $\rightarrow$ Port `10446`
  * `discord.com` $\rightarrow$ Port `10447`
* **Target Handshake Delegation**: When Xray receives a non-VLESS TLS connection (e.g., active probing by a censor), it passes the connection through to the real target website (`dest`). The prober receives the genuine, valid certificate from the cover site.

#### Verification

You can verify that the multi-SNI routing works correctly and maps every cover site to its genuine certificate using the verification script:

```bash
./scripts/verify-reality-sni.sh
```

This script queries the exit node using different SNI headers and checks if the returned certificate corresponds to the target cover site.

## Setting up the Raspberry Pi (Initial Provisioning)

To provision a fresh SD card for the Raspberry Pi Zero 2 W:

1. **Flash OS**:
    Use the official [Raspberry Pi Imager](https://www.raspberrypi.com/software/) to flash **Raspberry Pi OS Lite (64-bit)** onto your SD card. 
    *Crucial: Use the Imager's advanced options (gear icon) to configure your home WiFi credentials, set the hostname to `lokiguard`, and enable SSH with a default username (e.g., `admin`).*

2. **Boot & Connect**:
    Insert the SD card into the Pi and power it on. Wait ~2 minutes for the first boot to complete and join your WiFi. Access it via SSH:

    ```bash
    ssh admin@lokiguard.local
    # or use the Pi's assigned IP address
    ```

3. **Run Setup Script**:
    Once logged into the Pi, download and run the custom setup script. This script automatically installs Docker, configures the WiFi interfaces (hostapd), establishes the VNC desktop, and pulls the LokiGuard repository.

    ```bash
    git clone https://github.com/swiknaba/lokiguard.git ~/lokiguard
    cd ~/lokiguard
    ./scripts/setup_pi.sh
    ```

4. **Start the Router**:
    The setup script will guide you through the final steps. Copy the environment variables and start the container:

    ```bash
    cd ~/lokiguard/mobile-router
    cp .env.example .env
    nano .env # Configure your exit node settings
    docker compose up -d
    ```

## Hardware Requirements

> 🛒 **Looking to build this?** Check out the complete **[Hardware Shopping List](shoppinglist.md)** for exact part numbers and recommendations!

### Mobile Router

- Raspberry Pi Zero 2 W (or Raspberry Pi 4/5 if preferred)
- USB WiFi adapter with AP mode support
- High-endurance microSD card (32GB+)
- Micro USB to USB adapter (for the WiFi stick)
- Power supply or power bank

### Exit Node

- Any Linux server with Docker support
- 1GB RAM minimum
- Public IP (static or DDNS)

## Technology Stack

- **OS**: Raspberry Pi OS (Lite recommended)
- **Orchestration**: Docker Compose
- **Backend**: Ruby with [Kirei Framework](https://github.com/swiknaba/kirei)
- **Frontend**: Plain HTML/JavaScript
- **VPN**: WireGuard, V2Ray/VMess, Xray VLESS-XTLS-Reality

## Project Structure

```
lokiguard/
├── exit-node/           # Exit node implementation (launched via Docker Compose)
│   ├── backend/         # Ruby API (Kirei)
│   ├── wireguard/       # WireGuard VPN server
│   ├── v2ray/           # V2Ray stealth server
│   └── xray-vless/      # Xray VLESS-XTLS-Reality server (Ghost Mode)
├── mobile-router/       # Mobile router implementation
│   ├── backend/         # Ruby API (Kirei)
│   ├── frontend/        # Web dashboard UI
│   ├── config/          # Network configs
│   └── scripts/         # Startup scripts
```

## License

[MIT License](LICENSE)

## Contributing

Contributions are welcome! Please read the implementation plan and issues before submitting PRs.
