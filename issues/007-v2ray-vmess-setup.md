# V2Ray/VMess Stealth VPN Setup

## Description
Implement V2Ray with VMess protocol for stealth VPN connections that can evade deep packet inspection and censorship in heavily restricted countries like China and Iran. This is a critical component - cutting corners on stealth is NOT acceptable.

## Acceptance Criteria
- [x] Configure V2Ray server on exit nodes with VMess protocol
- [x] Configure V2Ray client on mobile router
- [x] WebSocket transport over TLS (port 443) - primary stealth mode
- [x] mKCP transport over UDP (port 8443) - alternative for UDP-friendly networks
- [x] Auto-generate UUIDs for client identification
- [x] Implement anti-detection obfuscation (Basic Fake TLS / headers included in templates)
- [ ] Test functionality from censored network simulations

## Technical Requirements

### Exit Node (Server)
- V2Ray server with VMess protocol
- **Multiple transport methods** for maximum compatibility:
  - WebSocket + TLS on port 443 (looks like HTTPS)
  - mKCP over UDP on port 8443 (looks like game/video traffic)
- Self-signed or Let's Encrypt certificate
- Anti-detection settings:
  - Fake TLS handshake
  - HTTP header obfuscation
  - Randomized WebSocket path
- Dynamic port allocation support

### Mobile Router (Client)
- V2Ray client with automatic transport fallback
- Try WebSocket+TLS first, fall back to mKCP if blocked
- Route traffic through v2ray-stealth interface
- Connection health monitoring

### Obfuscation Features (Critical for China/Iran)
- **Fake TLS fingerprint**: Mimic common browsers
- **HTTP header obfuscation**: Appear as legitimate web traffic
- **WebSocket path randomization**: Avoid signature detection
- **mKCP header types**: `dtls`, `srtp`, `wechat-video` for UDP
- **ALPN settings**: Proper TLS negotiation

## Configuration Examples

### Server Config (WebSocket+TLS)
```json
{
  "inbounds": [{
    "port": 443,
    "protocol": "vmess",
    "settings": {
      "clients": [{"id": "uuid", "alterId": 0}]
    },
    "streamSettings": {
      "network": "ws",
      "security": "tls",
      "wsSettings": {
        "path": "/randompath",
        "headers": {"Host": "cdn.example.com"}
      },
      "tlsSettings": {
        "serverName": "cdn.example.com",
        "alpn": ["h2", "http/1.1"]
      }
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
      "clients": [{"id": "uuid", "alterId": 0}]
    },
    "streamSettings": {
      "network": "kcp",
      "kcpSettings": {
        "mtu": 1350,
        "tti": 50,
        "uplinkCapacity": 5,
        "downlinkCapacity": 100,
        "congestion": false,
        "readBufferSize": 2,
        "writeBufferSize": 2,
        "header": {"type": "dtls"}
      }
    }
  }]
}
```

### Client Config (with fallback)
```json
{
  "outbounds": [
    {
      "tag": "primary",
      "protocol": "vmess",
      "settings": {
        "vnext": [{
          "address": "exit-node",
          "port": 443,
          "users": [{"id": "uuid", "alterId": 0}]
        }]
      },
      "streamSettings": {
        "network": "ws",
        "security": "tls",
        "wsSettings": {"path": "/randompath"}
      }
    },
    {
      "tag": "fallback",
      "protocol": "vmess",
      "settings": {
        "vnext": [{
          "address": "exit-node",
          "port": 8443,
          "users": [{"id": "uuid", "alterId": 0}]
        }]
      },
      "streamSettings": {
        "network": "kcp",
        "kcpSettings": {"header": {"type": "dtls"}}
      }
    }
  ],
  "routing": {
    "strategy": "rules",
    "settings": {
      "rules": [{
        "type": "field",
        "outboundTag": "primary",
        "network": "tcp,udp"
      }]
    }
  }
}
```

## Anti-Detection Testing

### Test against known DPI signatures:
- GFW (Great Firewall of China)
- Iran's filtering system
- Russia's TSPU

### Detection evasion checklist:
- [ ] TLS fingerprint matches common browsers
- [ ] No distinctive packet sizes
- [ ] Proper TLS ALPN negotiation
- [ ] HTTP headers appear normal
- [ ] Connection patterns look organic

## Files to Create
- `exit-node/v2ray/config-tls.json.template`
- `exit-node/v2ray/config-udp.json.template`
- `exit-node/v2ray/Dockerfile`
- `exit-node/scripts/setup-v2ray.sh`
- `mobile-router/config/v2ray/client-tls.json.template`
- `mobile-router/config/v2ray/client-udp.json.template`
- `mobile-router/scripts/v2ray-client.sh`

## Future Enhancements
- CDN fronting (Cloudflare/Azure)
- gRPC transport
- QUIC transport
- Dynamic path rotation per-connection

## Dependencies
- Issue #002 (Exit Node Docker Compose Setup)
- Issue #003 (Mobile Router Docker Compose Setup)

## Priority
High - Critical for target markets

## Labels
`enhancement`, `vpn`, `v2ray`, `stealth`, `networking`, `security`, `phase-2`
