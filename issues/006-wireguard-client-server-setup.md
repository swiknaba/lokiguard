# WireGuard Client/Server Configuration

## Description
Implement WireGuard VPN configuration for both exit nodes (server) and mobile router (client) with automatic key generation and secure tunnel establishment.

## Acceptance Criteria
- [x] Configure WireGuard server on exit nodes
- [x] Configure WireGuard client on mobile router
- [x] Implement automatic key generation and exchange
- [ ] Set up secure tunnel configuration (Partially done via templates)
- [x] Enable IP forwarding and NAT on exit nodes (in wg0.conf.template and docker-compose)
- [ ] Configure routing tables on mobile router
- [x] Add connection health monitoring
- [x] Create configuration templates

## Technical Requirements

### Exit Node (Server)
- Generate server private/public key pair
- Configure `wg0` interface
- Listen on port 51820/udp
- Allow client connections with proper authentication
- Enable IP forwarding (`net.ipv4.ip_forward=1`)
- Set up NAT rules with iptables
- Persistent configuration storage

### Mobile Router (Client)
- Generate client private/public key pair
- Fetch server public key from API
- Configure `wg-fast` interface
- Establish connection to exit node
- Route traffic through tunnel
- Handle connection failures gracefully
- Support multiple exit nodes

### Key Management
- Generate keys on first startup
- Store keys securely in persistent volumes
- Exchange public keys via API endpoints
- Support key rotation (future enhancement)

## Configuration Files

### Exit Node WireGuard Config
```ini
[Interface]
PrivateKey = <server-private-key>
Address = 10.66.66.1/24
ListenPort = 51820
PostUp = iptables -A FORWARD -i wg0 -j ACCEPT; iptables -t nat -A POSTROUTING -o eth0 -j MASQUERADE
PostDown = iptables -D FORWARD -i wg0 -j ACCEPT; iptables -t nat -D POSTROUTING -o eth0 -j MASQUERADE

[Peer]
PublicKey = <client-public-key>
AllowedIPs = 10.66.66.2/32
```

### Mobile Router WireGuard Config
```ini
[Interface]
PrivateKey = <client-private-key>
Address = 10.66.66.2/32
DNS = 9.9.9.9

[Peer]
PublicKey = <server-public-key>
AllowedIPs = 0.0.0.0/0
Endpoint = <server-ip>:51820
PersistentKeepalive = 25
```

## Files to Create
- `exit-node/wireguard/wg0.conf.template`
- `exit-node/scripts/setup-wireguard.sh`
- `mobile-router/config/wireguard/wg-fast.conf.template`
- `mobile-router/scripts/wireguard-client.sh`
- `mobile-router/scripts/wireguard-health-check.sh`

## Dependencies
- Issue #002 (Exit Node Docker Compose Setup)
- Issue #003 (Mobile Router Docker Compose Setup)
- Issue #004 (Exit Node API Endpoints)

## Priority
High

## Labels
`enhancement`, `vpn`, `wireguard`, `networking`, `phase-2`
