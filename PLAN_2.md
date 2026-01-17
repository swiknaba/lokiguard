# Project Master Document  
## Secure Portable VPN Mesh & Travel Router

---

## 1. Abstract (3-Sentence Summary)

We are building a **portable, dual-WiFi secure router** that tunnels all client traffic through a **self-hosted, multi-node VPN mesh** using WireGuard (fast) and V2Ray/vmess (stealth).  
The system is designed for hostile or untrusted networks (e.g. hotel WiFi, censored regions) and prioritizes **security, resilience, and ease of use for non-technical users**.  
It combines **containerized exit nodes**, automatic failover, and a **simple UX (SSID-based routing + web UI)** into a product-grade solution.

---

## 2. Goals & Non-Goals

### Goals
- Secure all client traffic on untrusted WiFi
- Resist censorship and VPN blocking
- Require **no VPN apps** on client devices
- Be usable by families and non-technical users
- Support redundancy and high availability
- Be fully containerized and reproducible

### Non-Goals
- Compete with mass-market consumer VPNs
- Hide usage from state-level adversaries with physical access
- Provide anonymity beyond normal VPN threat models

---

## 3. System Architecture Overview

### Components
1. **Portable Hotspot (Raspberry Pi)**
2. **Exit Nodes**
   - Home node (private, trusted)
   - VPS fallback nodes (higher bandwidth, redundancy)

### Core Concept
- One WiFi interface connects to the upstream network (hotel, café, mobile hotspot)
- One WiFi interface broadcasts secure SSIDs to users
- Traffic is routed based on SSID:
  - `Fast-Netz` → WireGuard (Layer 3)
  - `Stealth-Net` → V2Ray/vmess (Layer 5)

---

## 4. Exit Node Design (Home + VPS)

Each exit node runs **four Docker containers**:

### Containers
1. **fast-wireguard**
   - WireGuard server
   - High-speed, low-latency routing
2. **stealth-v2ray**
   - V2Ray with vmess
   - TLS / WebSocket / QUIC capable
   - Censorship-resistant
3. **bastion-ssh**
   - SSH jump host
   - Key-based auth only
   - Non-default port
4. **node-controller**
   - Health checks
   - Metrics
   - Optional dnsmasq
   - Status endpoint for monitoring

### Exit Node Security
- Firewall allows only:
  - WireGuard port
  - V2Ray port
  - SSH bastion port
- IP forwarding + NAT enabled
- Secrets managed via Docker volumes or secrets
- Minimal logging by default

---

## 5. Portable Hotspot Design (Mobile Pi)

### Hardware
- Raspberry Pi 4 or 5
- Two WiFi interfaces:
  - `wlan0`: upstream (hotel/public WiFi)
  - `wlan1`: access point (broadcast)

### Software Model
- **Single monolithic Docker container**
  - Chosen for simplicity and robustness
  - Easy reboot/restart for family usage

### Services Inside Container
- `hostapd` – multiple SSIDs
- `dnsmasq` – DHCP + DNS
- `iptables/nftables` – NAT, policy routing, kill switch
- `wireguard-client`
- `v2ray-client`
- `routing-agent` – failover & health logic
- `web-dashboard` – local configuration UI

---

## 6. Networking & Routing Logic

### SSID-Based Routing
- `Fast-Netz`
  - Routed via WireGuard
  - Optimized for speed and stability
- `Stealth-Net`
  - Routed via V2Ray/vmess
  - Optimized for censorship resistance

### Kill Switch
- No traffic allowed unless tunnel is active
- Prevents IP/DNS leaks if VPN drops

### DNS Security
- Ignore upstream DHCP DNS
- Force:
  - Static DNS (e.g. 1.1.1.1 / 9.9.9.9)
  - OR DNS-over-HTTPS (cloudflared)
- Prevents rogue DNS attacks common on hotel WiFi

---

## 7. Reliability & High Availability

### Exit Nodes
- Multiple nodes per protocol
- Ranked by latency and availability
- Easy addition/removal of nodes

### Hotspot
- Health checks for tunnels
- Automatic reconnect
- Automatic failover to next node
- All services restart automatically

### Failure Modes
- Internet down → hotspot still available
- Exit node down → automatic fallback
- VPN down → traffic blocked (safe failure)

---

## 8. Security Considerations

### Threats Addressed
- Rogue DNS
- MITM on public WiFi
- VPN blocking
- Accidental traffic leaks
- Non-technical user mistakes

### Measures
- Forced DNS
- Encrypted tunnels only
- Kill switch
- Local-only admin interface
- SSH hardening
- Optional panic endpoint (disable WiFi + VPN)

---

## 9. User Experience (UX)

### Target UX Principles
- No apps on client devices
- No per-device configuration
- Minimal decisions for users

### UX Features
- Choose WiFi network = choose behavior
- Local web UI (`192.168.x.1`)
  - Node selection
  - Status overview
  - Reconnect / reboot
- Optional:
  - QR code login
  - LED or OLED status display

---

## 10. Target Group Summary

### Primary Users
- Privacy-conscious professionals
- Digital nomads and travelers
- Expats in censored or surveilled regions
- Families wanting “safe WiFi everywhere”
- Raspberry Pi / self-hosting enthusiasts

### Market Reality
- Niche but highly motivated
- Estimated realistic reach:
  - ~70k–350k globally
- Users value:
  - Control
  - Reliability
  - Simplicity over flashy features

---

## 11. Product Differentiation

What makes this different:
- Multi-protocol (WireGuard + V2Ray)
- Self-hosted, not centralized VPN
- SSID-based routing (UX innovation)
- Dual-WiFi portable router
- Family-safe, app-free usage
- Designed for hostile networks by default

This is closer to a **personal, portable security appliance** than a traditional VPN.

---

## 12. Guidance for the Build Team

### Engineering Priorities
1. Stability over cleverness
2. Safe defaults everywhere
3. One-command recovery
4. Clear observability (status, logs)

### Product Priorities
- Make “secure by default” invisible
- Reduce configuration to choices, not settings
- Assume users will reboot instead of debug

### Long-Term Extensions
- Prebuilt images
- Hosted config generator
- Optional paid managed exit nodes
- Enterprise / journalist editions

---

## 13. Final Note

This system intentionally blurs the line between:
- VPN
- Travel router
- Privacy appliance

That is its strength.


## High-Level Summary (In Simple Words)

We're building a **"take-it-anywhere secure WiFi box"** — a small travel router (Raspberry Pi) that:

1. **Connects to sketchy WiFi** (hotels, airports, cafés) on one antenna
2. **Creates your own private WiFi networks** on another antenna that your family's phones/laptops connect to
3. **Sends ALL traffic through encrypted tunnels** back to servers you control (at home or on rented cloud servers)

**The clever part:** You broadcast **two WiFi network names**:
- **"Fast-Netz"** → Uses WireGuard (fast, but might get blocked in some countries)
- **"Stealth-Net"** → Uses V2Ray (slower, but disguised to look like normal web traffic — bypasses censorship)

Your family just picks a WiFi name. They don't install apps. They don't configure anything. If one tunnel breaks, it automatically switches to a backup. If everything fails, **no traffic leaks** — it just stops working (safe failure).

---

## Questions Before Building

## Architecture & Infrastructure

1. **Do you already have exit nodes set up?** (A home server? VPS accounts?) Or should I design this assuming you're starting from scratch?

2. **Home network specifics:** Does your home have a static IP, or dynamic? If dynamic, are you using a DDNS service?

3. **How many VPS exit nodes do you want to support initially?** (2? 5? Should it be easily expandable?)

## Hardware

4. **Which Raspberry Pi model exactly?** (Pi 4 with how much RAM? Pi 5?)

5. **Do you already own the two WiFi adapters**, or do you need recommendations? (Some chipsets work better with `hostapd` for AP mode)

6. **Power considerations:** Battery pack? Always plugged in? This affects watchdog/shutdown logic.

## Networking Details

7. **What IP ranges do you want for the client networks?** (e.g., `192.168.50.x` for Fast-Netz, `192.168.51.x` for Stealth-Net, or same subnet?)

8. **WireGuard topology:** Point-to-point between hotspot → each exit node? Or a mesh where exit nodes can talk to each other?

9. **V2Ray transport preference:** WebSocket+TLS? gRPC? QUIC? (Each has different detectability/performance tradeoffs)

10. **DNS preference:** Cloudflare (1.1.1.1), Quad9 (9.9.9.9), or full DNS-over-HTTPS via cloudflared?

## Security & Operations

11. **How do you want to manage secrets?** (Manual setup? Ansible? Shared git-crypt repo for configs?)

12. **Update strategy:** Pull new Docker images manually? Watchtower auto-updates? Something else?

13. **Monitoring/alerting:** Do you want push notifications if a tunnel goes down? Where? (Telegram? Email? Just local LED?)

## UX / Web Dashboard

14. **Web dashboard auth:** Password-protected? Or open since it's local-only? What about if someone malicious connects to your SSID?

15. **What actions should the web UI allow?**
    - View status only?
    - Change which exit node is active?
    - Change WiFi credentials?
    - Reboot device?
    - Full config editing?

16. **Physical interface:** Do you want an OLED display or LED indicators? If yes, what info should they show?

## Priorities & Scope

17. **What's the MVP?** Should I design everything at once, or build in phases (e.g., Phase 1: WireGuard only, Phase 2: Add V2Ray, Phase 3: Failover)?

18. **Testing strategy:** Do you have a way to simulate "censored network" conditions, or should we build blind and test in production?

19. **Who maintains this long-term?** Just you? Should docs assume a technical user or be written for someone less technical?
