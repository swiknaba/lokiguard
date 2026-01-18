---
trigger: always_on
---

# Project Context: LokiGuard

**LokiGuard** is a portable Raspberry Pi-based VPN router that tunnels traffic from a secure WiFi hotspot through self-hosted exit nodes.

## Core Architecture
1. **Mobile Router (Client)**:
   - **Hardware**: Raspberry Pi 4/5.
   - **OS**: Alpine Linux running a **single monolithic Docker container**.
   - **Responsibilities**: Broadcast security WiFi (`wlan1`), connect to untrusted upstream WiFi (`wlan0`), route traffic via VPN.
   - **Stack**: `hostapd`, `wpa_supplicant`, WireGuard, V2Ray, Ruby (Kirei) API, Vanilla JS Dashboard.

2. **Exit Node (Server)**:
   - **Hardware**: VPS or Home Server.
   - **Stack**: Docker Compose with 4 services:
     - `wireguard-server`: Fast UDP tunnels.
     - `v2ray-server`: Stealth VMess tunnels (TLS/WebSocket/QUIC).
     - `bastion-ssh`: Emergency access.
     - `api-controller`: Ruby (Kirei) API for key exchange & node info.

## Key Design Principles
*   **Secure by Default**: Kill switch enabled (no VPN = no traffic).
*   **Simple UX**: 192.168.4.1 dashboard. Connect & Go. No apps on client devices.
*   **Resiliency**: "One-command recovery" (restart container). Stealth mode for censorship resistance.

## Tech Stack
*   **OS**: Alpine Linux (version 3.23)
*   **Orchestration**: Docker Compose.
*   **Backend**: Ruby 3.4.7 + Kirei Framework.
*   **Frontend**: Plain HTML/CSS/JS (Vanilla).
*   **VPN**: WireGuard & V2Ray/VMess.