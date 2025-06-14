# LokiGuard

## Overview - From a user perspective

Bring a mobile router with you to any hotel or public WiFi. It can connect to the local network via WiFi or LAN cable.

It spawns a secure WiFi network, which let's you connect to the general internet using a remote VPN server.

Optionally, have a VPN server running in your home.

You can access the mobile router via a web interface to configure the VPN (switch server, reboot, ..).

## Technical Overview

A dual-WiFi portable router securely tunnels all traffic from client devices through a self-hosted mesh of WireGuard and V2Ray exit nodes, including a private home node and fallback VPSs.

Each node runs containerized VPN, SSH, and controller services; the Pi acts as a hotspot and controller, selecting tunnels based on speed or stealth.

Security, reliability, and user experience are built in — from DNS protection to a friendly dashboard and automatic fallback logic.

## High-Level Implementation Plan

### Remote Exit Nodes (Home + VPSs)

This can be a server from any provider or e.g. a raspberry PI in your home.
We need to harden the host firewall; expose only necessary ports (VPN + SSH).

All services are dockerized, the following services are needed:

* wireguard-server: fast Layer 3 VPN
* v2ray-stealth: obfuscated vmess tunnel
* bastion-ssh: jump host with SSH key-based auth
* controller: handles healthchecks, dnsmasq, monitoring

### Mobile Hotspot Setup

This is based on a Raspberry PI.

Add 2 WiFi interfaces:

* wlan0: connects to hotel/public WiFi
* wlan1: broadcasts Fast-Net and Stealth-Net SSIDs

Run a single Docker container with: hostapd, dnsmasq, iptables, wireguard-client, v2ray-client, routing-agent, dashboard

Security Measures:

* Force secure DNS (1.1.1.1 or DoH)
* Add iptables-based kill switch
* Bind dashboard to LAN only, require password or 2FA
* SSH hardened via keys, custom port, optional allowlist

Reliability + UX Enhancements:

* Auto-reconnect tunnels via healthchecks
* Provide fallback exit nodes per SSID

Web UI for:

* Tunnel selection
* Real-time status
* Manual reconnect
* Optional: LED or screen for live feedback
* On boot: check if updated Docker images are available, if yes, pull before launching the container (on error, boot the existing container)

## Detailed Plan

### Remote Exit Node Setup (Home + VPSs)

Each node runs in Docker.

#### Containers

* `wireguard-server`: Exposes VPN (Layer 3) on port 51820 (UDP)
* `v2ray-stealth`: vmess protocol, obfuscated with WebSocket/TLS/QUIC (port 443 or 8443)
* `bastion-ssh`: SSH jump host (non-default port, key-based auth)
* `node-controller`: DNS/DHCP (dnsmasq), metrics, healthchecks

#### Steps

* Harden firewall: allow only WireGuard, V2Ray, SSH ports
* Enable IP forwarding
* Set up NAT rules for outbound traffic
* Use Docker volumes/secrets to manage credentials/configs
* Optionally expose metrics via `/status.json` endpoint

### Mobile Hotspot

This can be based on a Raspberry PI.

Uses two WiFi interfaces:

* `wlan0`: connects to hotel/public WiFi (via `wpa_supplicant` or `nmcli`)
* `wlan1`: hosts AP (`hostapd`) with SSIDs:
  * `Fast-Net` → routes via WireGuard
  * `Stealth-Net` → routes via V2Ray

Software can run in a single Docker container (monolithic), with:

* `hostapd`: Broadcasts SSIDs
* `dnsmasq`: Assigns DHCP, forwards DNS
* `iptables`: NAT + kill switch logic
* `wireguard-client`: Connects to selected WireGuard exit
* `v2ray-client`: Connects to selected vmess node
* `routing-agent`: Detects tunnel health, performs failover
* `dashboard`: Local web UI on `192.168.x.1:8080`

Additional ideas:

* Auto-start container at boot
* Configurable via `.env` or mounted config volume
* Optionally support OTA updates

### Security Enhancements

* Force static DNS (e.g. 1.1.1.1) or use DNS-over-HTTPS with `cloudflared`
* Add iptables kill switch:
  * Drop all outbound traffic if VPN is down
* Harden SSH:
  * Disable passwords
  * Use port knocking or IP allowlist (optional)
* Secure dashboard:
  * Bind to hotspot interface only
  * Require password

### Reliability Measures

* Use `healthcheck` scripts to:
  * Monitor VPN tunnel connectivity
  * Restart containers on failure
  * Auto-switch to fallback nodes
* Log tunnel uptime + connection errors (to `/tmp` or RAMdisk)
* Set `restart: always` in all Docker containers

### User Experience (UX)

* Web UI:
  * Select active exit node (dropdown)
  * Show live tunnel status (latency, IP, node name)
  * Toggle fast/stealth mode
  * Reboot / reconnect buttons
* Visual feedback:
  * Optional OLED screen or LED for status
* Automatic dashboard load:
  * Redirect clients to `192.168.x.1` on connect
* One-container restart:
  * Easy reboot by non-techy users (e.g. family)
* Optional QR code for WiFi + dashboard login

### Optional Enhancements

* Add Prometheus metrics endpoint
* Track per-device usage via `iptables` accounting
* Implement DoH proxy inside container
