# V2Ray/VMess Stealth VPN Setup

## Description
Implement V2Ray with VMess protocol for stealth VPN connections that can evade deep packet inspection and censorship in restrictive countries like China.

## Acceptance Criteria
- [ ] Configure V2Ray server on exit nodes with VMess protocol
- [ ] Configure V2Ray client on mobile router
- [ ] Support both TLS and UDP transport methods
- [ ] Auto-generate UUIDs for client identification
- [ ] Implement WebSocket transport over TLS (port 443)
- [ ] Implement mKCP transport over UDP (port 8443)
- [ ] Add automatic transport method selection
- [ ] Create obfuscation configurations
- [ ] Test against common DPI detection methods

## Technical Requirements

### Exit Node (Server)
- V2Ray server with VMess protocol
- Multiple transport methods (WebSocket+TLS, mKCP+UDP)
- Port 443 for TLS (appears as HTTPS traffic)
- Port 8443 for UDP (appears as UDP game traffic)
- Automatic certificate generation
- Dynamic port allocation support
- Anti-detection headers and settings

### Mobile Router (Client)
- V2Ray client with automatic failover
- Support both transport methods
- Automatic transport detection and switching
- Connection health monitoring
- Configuration via API endpoints
- Route traffic through `v2ray-stealth` interface

### Obfuscation Features
- Fake TLS handshake
- HTTP header obfuscation
- Traffic masquerading as legitimate websites
- Dynamic port and path rotation
- CDN fronting support (future)

## Configuration Examples

### Server Config (WebSocket+TLS)
```json
{
  "inbounds": [{
    "port": 443,
    "protocol": "vmess",
    "settings": {
      "clients": [{"id": "uuid", "level": 1, "alterId": 0}]
    },
    "streamSettings": {
      "network": "ws",
      "security": "tls",
      "wsSettings": {"path": "/websocket"},
      "tlsSettings": {"serverName": "example.com"}
    }
  }]
}
```

### Server Config (mKCP+UDP)
```json
{
  "inbounds": [{
    "port": 8443,
    "protocol": "vmess",
    "settings": {
      "clients": [{"id": "uuid", "level": 1, "alterId": 0}]
    },
    "streamSettings": {
      "network": "mkcp",
      "kcpSettings": {"header": {"type": "dtls"}}
    }
  }]
}
```

### Client Config Template
```json
{
  "outbounds": [{
    "protocol": "vmess",
    "settings": {
      "vnext": [{
        "address": "server-ip",
        "port": 443,
        "users": [{"id": "uuid", "level": 1, "alterId": 0}]
      }]
    },
    "streamSettings": {
      "network": "ws",
      "security": "tls",
      "wsSettings": {"path": "/websocket"}
    }
  }]
}
```

## Files to Create
- `exit-node/v2ray/config-tls.json.template`
- `exit-node/v2ray/config-udp.json.template`
- `exit-node/scripts/setup-v2ray.sh`
- `mobile-router/config/v2ray/client-tls.json.template`
- `mobile-router/config/v2ray/client-udp.json.template`
- `mobile-router/scripts/v2ray-client.sh`
- `mobile-router/scripts/v2ray-health-check.sh`

## Dependencies
- Issue #002 (Exit Node Docker Compose Setup)
- Issue #003 (Mobile Router Docker Compose Setup)
- Issue #004 (Exit Node API Endpoints)

## Priority
High

## Labels
`enhancement`, `vpn`, `v2ray`, `stealth`, `networking`, `phase-2`
