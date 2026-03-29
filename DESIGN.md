# High-Level System Design

```mermaid
flowchart TD
    subgraph Clients["📱 Client Devices"]
        ClientNodes["Phone, Laptop, etc.<br>(192.168.4.x)"]
    end

    subgraph Router["🛡️ Mobile Router (Raspberry Pi)"]
        direction TB
        Hotspot["hostapd / dnsmasq<br>(wlan1)"]
        Dashboard["Web Dashboard<br>(Vue/JS + Ruby/Kirei)"]
        VPNClient["VPN Clients<br>(WireGuard / V2Ray)"]
        IPTables["iptables<br>Routing & NAT"]
        WPA["wpa_supplicant<br>(wlan0)"]
        
        Dashboard -.->|Configure| VPNClient
        Hotspot <--> IPTables
        VPNClient <--> IPTables
        IPTables <--> WPA
    end

    ClientNodes <--"WiFi"--> Hotspot

    subgraph Untrusted["Untrusted Network"]
        Cafe["Hotel / Cafe WiFi"]
    end

    WPA <--> Cafe
    Cafe <--> Internet((Internet))

    subgraph CF["Cloudflare Network"]
        CF_Proxy["Cloudflare Proxy<br>(Orange Cloud)"]
        CF_DNS["Cloudflare DNS<br>(Grey Cloud)"]
    end

    Internet <--"HTTPS/WSS<br>(Stealth Mode)"--> CF_Proxy
    Internet <--"UDP / TCP<br>(Fast Mode / Admin)"--> CF_DNS

    subgraph Hetzner["Hetzner Exit Node (wireguard.example.com)"]
        Traefik{"Traefik v3 Proxy<br>(Ports 80/443)"}
        WGServer["WireGuard Server<br>(UDP 51820)"]
        Bastion["SSH Bastion<br>(TCP 2222)"]
        
        subgraph WebProxy["Docker 'web-proxy' Network"]
            V2Ray["V2Ray Server<br>(VMess over WS)"]
            API["Backend API<br>(Ruby/Kirei)"]
        end
    end

    CF_Proxy --"mTLS Authenticated<br>Origin Pull"--> Traefik
    Traefik --> V2Ray
    Traefik --> API
    
    CF_DNS -.->|"UDP 51820"| WGServer
    CF_DNS -.->|"TCP 2222"| Bastion

    WGServer --> CleanNet((Clean Internet<br>Anonymized IP))
    V2Ray --> CleanNet
```

## Data Flow

1.  **Connection**: User connects devices to `lokiguard` (wlan1).
2.  **Dashboard**: User accesses the Frontend (Vue/JS) to select mode (Fast/Stealth) and proxy through upstream WiFi (wlan0).
3.  **Backend**: The Frontend communicates with the local Ruby Backend to configure networking.
4.  **Tunneling**:
    *   **Fast Mode**: Traffic routed directly to Hetzner via Cloudflare DNS (Grey Cloud) using WireGuard (UDP 51820).
    *   **Stealth Mode**: Traffic routed to Cloudflare Proxy (Orange Cloud) via HTTPS/WSS (VMess over WS), then securely reverse-proxied via mTLS Authenticated Origin Pulls to Traefik on the Hetzner Server.
5.  **Exit Node Processing**: The Hetzner server deciphers the WireGuard or V2Ray traffic.
6.  **Internet Access**: The Exit Node routes the decrypted traffic out to the Internet, anonymizing the user's original IP.

## Key Components

*   **Mobile Router**: The deployable unit for the user. It handles the "hostile" environment functionality (captive portals, WiFi scanning) and tunnel establishment.
*   **Hetzner Exit Node**: The stable, cloud-based anchor point. Managed outside this repo, it provides clean IP routing through Traefik, V2Ray, and WireGuard.
