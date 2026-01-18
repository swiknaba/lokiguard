# LokiGuard Setup Guide

This guide walks you through setting up LokiGuard from scratch.

## Prerequisites

### Hardware Requirements

#### Exit Node (Home or Cloud)
- Any Linux server with Docker support
- Raspberry Pi 4 (4GB+) for home deployment
- VPS (1GB RAM minimum) for cloud deployment
- Public IP address (static or DDNS)

#### Mobile Router
- Raspberry Pi 4 (4GB recommended) or Pi 5
- USB WiFi adapter with AP mode support (recommended: RTL8812AU, MT7612U)
- High-endurance microSD card (32GB+) or USB SSD
- Power supply or power bank (10,000+ mAh with USB-C PD)

### Software Requirements
- Docker and Docker Compose
- Git

## Part 1: Exit Node Setup

### Option A: Home Exit Node

1. **Install Docker on your server**:
   ```bash
   curl -fsSL https://get.docker.com | sh
   sudo usermod -aG docker $USER
   ```

2. **Clone the repository**:
   ```bash
   git clone https://github.com/your-org/lokiguard.git
   cd lokiguard/exit-node
   ```

3. **Configure environment**:
   ```bash
   cp .env.example .env
   # Edit .env with your settings
   nano .env
   ```

4. **Start the services**:
   ```bash
   docker-compose up -d
   ```

5. **Verify health**:
   ```bash
   curl http://localhost:8080/healthz
   # Should return 204 No Content
   ```

6. **Configure your router/firewall**:
   - Forward port 51820/UDP (WireGuard)
   - Forward port 443/TCP (V2Ray TLS)
   - Forward port 8443/UDP (V2Ray mKCP)
   - Forward port 2222/TCP (SSH bastion)

### Option B: Cloud Exit Node (VPS)

1. **Provision a VPS** (DigitalOcean, AWS, Hetzner, etc.)
   - Recommended: 1GB RAM, 1 vCPU
   - Ubuntu 22.04 or Debian 12

2. **Follow steps 1-5 from Home Exit Node setup**

3. **Configure cloud firewall** (security group):
   - Allow 51820/UDP from any
   - Allow 443/TCP from any
   - Allow 8443/UDP from any
   - Allow 2222/TCP from your IP only

## Part 2: Mobile Router Setup

### Flash Alpine Linux

1. **Download Alpine Linux for Raspberry Pi**:
   ```bash
   wget https://dl-cdn.alpinelinux.org/alpine/v3.19/releases/aarch64/alpine-rpi-3.19.0-aarch64.tar.gz
   ```

2. **Flash to SD card** (adjust /dev/sdX):
   ```bash
   # Format SD card as FAT32
   sudo mkfs.vfat -F 32 /dev/sdX1
   
   # Mount and extract
   sudo mount /dev/sdX1 /mnt
   sudo tar -xzf alpine-rpi-3.19.0-aarch64.tar.gz -C /mnt
   sudo umount /mnt
   ```

3. **Boot and configure Alpine**:
   ```bash
   # On first boot
   setup-alpine
   # Enable community repository
   # Install Docker
   apk add docker docker-compose
   rc-update add docker boot
   service docker start
   ```

### Deploy LokiGuard

1. **Clone the repository**:
   ```bash
   git clone https://github.com/your-org/lokiguard.git
   cd lokiguard/mobile-router
   ```

2. **Configure environment**:
   ```bash
   cp .env.example .env
   nano .env
   ```

3. **Start the router**:
   ```bash
   docker-compose up -d
   ```

4. **Connect to the WiFi**:
   - Look for "LokiGuard-WiFi" network
   - Connect with your configured password
   - Open http://192.168.4.1:8080 in browser

## Part 3: Connecting Everything

1. **Access the dashboard** at http://192.168.4.1:8080

2. **Configure exit nodes** in the dashboard or `.env`

3. **Connect to upstream WiFi** (hotel network):
   - Use the dashboard to scan and connect
   - Complete any captive portal authentication

4. **Select VPN mode**:
   - **Fast**: Uses WireGuard (better speed)
   - **Stealth**: Uses V2Ray (evades blocking)

5. **Verify connection**:
   - Dashboard shows "Connected" status
   - Check your public IP has changed

## Troubleshooting

See [troubleshooting.md](./troubleshooting.md) for common issues.

## Security Notes

- Change default passwords immediately
- Keep exit nodes updated
- Monitor logs for unusual activity
- Use strong WiFi passwords
