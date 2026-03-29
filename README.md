# LokiGuard

A portable Raspberry Pi-based VPN router that creates secure tunnels through self-hosted exit nodes using WireGuard (fast) and V2Ray/VMess (stealth) protocols.

## Overview

**User Experience**: Connect to hotel/public WiFi, then broadcast a secure WiFi network that tunnels all traffic through your own exit nodes. No VPN apps needed on client devices.

```
┌─────────────────┐     ┌────────────────────────┐     ┌───────────────┐
│  Client Devices │     │     Mobile Router      │     │   Exit Node   │
│ (Phone, Laptop) │ ──▶ │    (Raspberry Pi)      │ ──▶ │ (Home/Cloud)  │ ──▶ Internet
│                 │WiFi │  lokiguard        │ VPN │               │
└─────────────────┘     └────────────────────────┘     └───────────────┘
                              │
                              ▼
                        Hotel/Public WiFi
```

## Features

- 🔒 **Secure by Default**: All traffic encrypted through VPN tunnels
- 🚀 **Two VPN Modes**: Fast (WireGuard) and Stealth (V2Ray/VMess)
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

Tap **Fast** or **Stealth** on the dashboard. The status will show "connecting" → "connected" with the exit node's public IP.

### 4. Connecting to a New WiFi (Hotel / Travel)

The Pi connects to the upstream (hotel/public) WiFi via `wlan0`. To switch networks:

1. **Power on the Pi** and connect your phone to the `lokiguard` WiFi
2. **SSH into the Pi** from your phone (using [Termius](https://termius.com/) or similar):
   ```bash
   ssh admin@192.168.4.1
   ```
3. **Edit the network config** to add the new WiFi network:
   ```bash
   sudo nano /boot/firmware/network-config
   ```
4. **Add the hotel network** under `access-points`:
   ```yaml
   network:
     version: 2
     ethernets:
       eth0:
         dhcp4: true
         dhcp6: true
         optional: true
     wifis:
       wlan0:
         dhcp4: true
         regulatory-domain: "DE"
         optional: true
         access-points:
           "Your-Home-WiFi":
             password: "home-password"
           "Hotel-WiFi-Name":
             password: "hotel-password"
           "Wifi SSID without PW": {}
   ```
5. **Reboot the Pi** to apply:
   ```bash
   sudo reboot
   ```
6. Reconnect to `lokiguard` WiFi and select a VPN mode on the dashboard

#### Adding WiFi via NetworkManager (Recommended)

The Pi uses **NetworkManager** to manage WiFi connections. You can add networks directly via `nmcli` — this is often easier than editing the config file, and it handles non-ASCII SSIDs (e.g. Korean, Japanese) correctly.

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

## Quick Start

### Exit Node (VPS or Home Server)

```bash
git clone https://github.com/your-org/lokiguard.git
cd lokiguard/exit-node
cp .env.example .env
# Edit .env with your settings
docker compose up -d
```

### Mobile Router (Raspberry Pi)

```bash
git clone https://github.com/your-org/lokiguard.git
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

Add this subscription URL to your client — it auto-updates whenever credentials change:

```
https://exit.example.com/api/subscribe
```

**Manual fallback:** If your client doesn't support subscriptions, fetch the current UUID and WebSocket path:

```bash
curl -s https://exit.example.com/api/node-info | python3 -m json.tool
```

Configure a VMess connection with: `host=exit.example.com`, `port=443`, `tls=true`, `network=ws`, and the UUID + path from above.

## Setting up the Raspberry Pi (Initial Provisioning)

To provision a fresh SD card for the Raspberry Pi Zero 2 W using your Mac:

1. **Prepare**:
    Start by cloning this repository on your macOS machine.
    Copy `scripts/.env.example` to `scripts/.env` and configure your WiFi credentials and GitHub usernames (for SSH access).

    ```bash
    cp scripts/.env.example scripts/.env
    nano scripts/.env
    ```

2. **Flash & Configure**:
    Run the setup script. This will download Alpine Linux, flash it to your SD card, and inject your WiFi/SSH configuration seamlessly.

    ```bash
    ./scripts/setup_sd_card.sh
    ```

    *Follow the prompts carefully. You will need to select your SD card from the list.*

3. **Boot**:
    Insert the SD card into the Pi and power it on. Wait ~2 minutes for the first boot.

4. **Connect**:
    The Pi should be on your WiFi network. Access it via SSH (keys are auto-injected):

    ```bash
    ssh root@<PI_IP_ADDRESS>
    # or potentially
    ssh root@alpine
    ```

## Documentation

- [Setup Guide](docs/setup-guide.md) - Complete installation instructions
- [Troubleshooting](docs/troubleshooting.md) - Common issues and solutions
- [Architecture](DESIGN.md) - System design overview

## Hardware Requirements

### Mobile Router

- Raspberry Pi 4 (4GB RAM recommended) or Pi 5
- USB WiFi adapter with AP mode support
- High-endurance microSD card (32GB+)
- Power supply or power bank

### Hardware Identity (MAC Addresses)

- **Raspberry Pi Onboard WiFi (wlan0)**: `88:A2:9E:85:A3:36`
- **USB WiFi Adapter (wlan1)**: `1C:BF:CE:F4:24:57`

### Exit Node

- Any Linux server with Docker support
- 1GB RAM minimum
- Public IP (static or DDNS)

## Technology Stack

- **OS**: Alpine Linux
- **Orchestration**: Docker Compose
- **Backend**: Ruby with [Kirei Framework](https://github.com/swiknaba/kirei)
- **Frontend**: Plain HTML/JavaScript
- **VPN**: WireGuard, V2Ray/VMess

## Project Structure

```
lokiguard/
├── exit-node/           # Exit node implementation
│   ├── backend/         # Ruby API (Kirei)
│   ├── wireguard/       # WireGuard VPN server
│   ├── v2ray/           # V2Ray stealth server
│   ├── bastion-ssh/     # SSH jump host
│   └── nginx/           # Reverse proxy
├── mobile-router/       # Mobile router implementation
│   ├── backend/         # Ruby API (Kirei)
│   ├── frontend/        # Web dashboard UI
│   ├── config/          # Network configs
│   └── scripts/         # Startup scripts
└── docs/                # Documentation
```

## License

[MIT License](LICENSE)

## Contributing

Contributions are welcome! Please read the implementation plan and issues before submitting PRs.
