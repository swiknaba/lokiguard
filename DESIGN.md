# High-Level System Design

```ascii
+-----------------------+           +-----------------------------+           +----------------+
|    Client Devices     |           |       Mobile Router         |           |   Exit Node    |
| (Phone, Laptop, etc.) |   WiFi    |      (Raspberry Pi)         |  Tunnel   | (Home / Cloud) |
|                       | <-------> |                             | <-------> |                |
|  [ 192.168.4.x ]      | (wlan1)   | [ Monolithic Container ]    | (VPN)     |  [ Services ]  |
+-----------------------+           |                             |           |                |
                                    | - hostapd (Hotspot)         |           | - WireGuard    |
                                    | - dnsmasq (DHCP/DNS)        |           | - V2Ray        |
                                    | - wpa_supplicant (Upstream) |           | - SSH Bastion  |
                                    | - VPN Clients (WG/V2Ray)    |           | - Backend API  |
                                    | - Backend (Ruby/Kirei)      |           |                |
                                    | - Frontend (Vue/JS)         |           +-------+--------+
                                    | - iptables (Routing/NAT)    |                   |
                                    +--------------+--------------+                   |
                                                   |                                  |
                                                   | (wlan0)                          | Traffic
                                                   v                                  v
                                    +--------------+--------------+           +-------+--------+
                                    |      Untrusted Network      |           |    Internet    |
                                    |   (Hotel WiFi, Cafe, etc.)  |           |                |
                                    +-----------------------------+           +----------------+
```

## Data Flow

1.  **Connection**: User connects devices to `LokiGuard-WiFi` (wlan1).
2.  **Dashboard**: User accesses the Frontend (Vue/JS) to select mode (Fast/Stealth) and connect to upstream WiFi.
3.  **backend**: The Frontend communicates with the local Ruby Backend to configure networking.
4.  **Tunneling**:
    *   **Fast Mode**: Traffic routed via WireGuard (UDP 51820).
    *   **Stealth Mode**: Traffic routed via V2Ray (VMess over TLS/443 or mKCP/8443).
5.  **Exit Strategy**: Encrypted traffic travels through the untrusted network to the Exit Node.
6.  **Internet Access**: Exit Node decrypts traffic and routes it to the Internet, masking the original IP.

## Key Components

*   **Mobile Router**: The deployable unit for the user. It handles the "hostile" environment functionality (captive portals, WiFi scanning) and tunnel establishment.
*   **Exit Node**: The stable anchor point. It provides the clean IP address and secure entry point to the internet.
