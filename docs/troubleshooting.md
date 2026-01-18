# LokiGuard Troubleshooting Guide

## Quick Recovery

**When in doubt, restart:**
```bash
docker-compose restart
```

This solves most issues. LokiGuard is designed for one-command recovery.

---

## Common Issues

### Mobile Router

#### Cannot see "LokiGuard-WiFi" network

**Symptoms**: WiFi network doesn't appear on devices

**Causes & Solutions**:
1. **USB WiFi adapter not recognized**
   ```bash
   lsusb  # Check if adapter appears
   ip link  # Check for wlan1 interface
   ```
   
2. **hostapd failed to start**
   ```bash
   docker-compose logs | grep hostapd
   # Check for "Could not configure driver mode" errors
   ```
   
3. **Wrong WiFi adapter for AP mode**
   - Not all adapters support AP mode
   - Recommended: RTL8812AU, MT7612U chipsets

#### Dashboard not accessible at 192.168.4.1:8080

**Symptoms**: Browser times out or connection refused

**Causes & Solutions**:
1. **Not connected to LokiGuard-WiFi**
   - Ensure you're on the LokiGuard network, not hotel WiFi

2. **Container not running**
   ```bash
   docker-compose ps
   docker-compose up -d
   ```

3. **Wrong IP address**
   - Check your device's gateway: should be 192.168.4.1

#### VPN shows "Disconnected"

**Symptoms**: Dashboard shows red status, no internet through VPN

**Causes & Solutions**:
1. **Exit node unreachable**
   ```bash
   # From mobile router
   ping exit-node-ip
   curl http://exit-node-ip:8080/healthz
   ```

2. **Upstream internet not working**
   - Check if hotel WiFi requires login (captive portal)
   - Dashboard should show "Hotel login required"

3. **WireGuard handshake failing**
   ```bash
   wg show  # Check for "latest handshake" timestamp
   ```
   - Verify exit node is running
   - Check firewall allows UDP 51820

#### Captive portal not working

**Symptoms**: Hotel login page doesn't appear

**Causes & Solutions**:
1. **Dashboard should show "Portal Mode"** when captive detected
2. Open http://neverssl.com in a new tab
3. Complete hotel login
4. Return to dashboard and click "I've logged in"

#### Slow internet speeds

**Symptoms**: VPN connection works but speed is poor

**Causes & Solutions**:
1. **Try Fast mode** (WireGuard) instead of Stealth
2. **Check exit node location** - closer is faster
3. **Hotel WiFi may be throttling**
   - Try Stealth mode to bypass throttling
4. **Check Pi temperature**
   ```bash
   cat /sys/class/thermal/thermal_zone0/temp
   # Should be under 70000 (70°C)
   ```

---

### Exit Node

#### Health check failing

**Symptoms**: `/healthz` returns error or timeout

**Causes & Solutions**:
1. **Container not running**
   ```bash
   docker-compose ps
   docker-compose up -d
   ```

2. **Port not exposed**
   ```bash
   netstat -tlnp | grep 8080
   ```

#### WireGuard clients can't connect

**Symptoms**: Mobile router can't establish tunnel

**Causes & Solutions**:
1. **Port 51820/UDP not open**
   ```bash
   # Check firewall
   iptables -L -n | grep 51820
   # Or for cloud: check security group
   ```

2. **Keys not matching**
   ```bash
   # Check server public key
   curl http://localhost:8080/public-key
   # Compare with mobile router config
   ```

3. **NAT/Firewall blocking UDP**
   - Some networks block UDP entirely
   - Try V2Ray (Stealth mode) instead

#### V2Ray clients can't connect

**Symptoms**: Stealth mode fails, TLS handshake errors

**Causes & Solutions**:
1. **Certificate issues**
   ```bash
   docker-compose logs v2ray
   # Check for TLS errors
   ```

2. **Port 443 already in use**
   ```bash
   netstat -tlnp | grep 443
   # Stop conflicting service
   ```

3. **UUID mismatch**
   - Regenerate and sync UUIDs between server/client

---

## Log Locations

### Mobile Router
```bash
# All container logs
docker-compose logs -f

# Specific service
docker-compose logs lokiguard-router

# System metrics
cat /var/run/lokiguard/metrics.json
```

### Exit Node
```bash
# All services
docker-compose logs -f

# Individual services
docker-compose logs wireguard
docker-compose logs v2ray
docker-compose logs api
```

---

## Emergency Recovery

### Factory Reset (Mobile Router)
```bash
cd /opt/lokiguard
docker-compose down -v
rm -rf /var/run/lokiguard/*
docker-compose up -d
```

### Regenerate VPN Keys
```bash
# On exit node
docker-compose exec wireguard wg genkey | tee privatekey | wg pubkey > publickey
docker-compose restart wireguard

# Then update mobile router with new public key
```

---

## Getting Help

1. Check logs first: `docker-compose logs`
2. Verify network connectivity
3. Try restarting: `docker-compose restart`
4. Check GitHub issues for similar problems
