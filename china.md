# LokiGuard in China (Great Firewall)

## Status

**V2Ray Stealth Mode: ✅ Working**
V2Ray successfully tunnels all traffic through the GFW. The combination of VMess over WebSocket/TLS on port 443, routed through Cloudflare CDN (`exit.example.com`), makes the traffic indistinguishable from normal HTTPS browsing. The GFW does not block it because probing the domain returns a legitimate Cloudflare-fronted response.

**WireGuard Fast Mode: ❌ Blocked**
WireGuard does not work in China. The GFW identifies WireGuard's distinctive UDP handshake pattern on port 51820 via Deep Packet Inspection (DPI) and silently drops the packets. The client appears "connected" (the handshake partially completes) but `0 B received` — no data ever flows back. This is not a LokiGuard bug; it is expected behavior. Commercial VPN providers like Mullvad that advertise WireGuard support in China use additional obfuscation layers (e.g., UDP-over-TCP wrappers, Shadowsocks tunnels, or rotating thousands of IPs) that raw WireGuard does not have.

## Lessons Learned (March 2026)

### Hotel WiFi is adversarial
Chinese hotel WiFi networks are far more restrictive than typical networks:

- **Public DNS is blocked.** UDP packets to `9.9.9.9`, `1.1.1.1`, etc. on port 53 are silently dropped. Only the hotel's DHCP-assigned gateway (e.g. `192.168.1.1`) can resolve DNS. LokiGuard must use the upstream gateway for the Pi's own DNS, not a hardcoded public resolver.
- **ICMP is dropped.** Path MTU Discovery (PMTUD) fails because the network drops `Fragmentation Needed` ICMP packets. This causes TLS handshakes to stall after a few seconds once packet sizes exceed the real MTU. Fix: clamp TCP MSS to 1360 via `iptables -t mangle` and set WireGuard tunnel MTU to 1280.
- **IPv6 is advertised but broken.** DNS resolvers like `getent hosts` return IPv6 addresses (e.g. `2606:4700:...`) that are not actually routable. All hostname resolution must be filtered to IPv4 explicitly.

### Why V2Ray works

V2Ray's stealth comes from three layers:

1. **Protocol camouflage** — VMess payloads are wrapped inside standard WebSocket frames over TLS on port 443. To any observer, it looks like a normal HTTPS connection.
2. **Cloudflare CDN fronting** — Traffic goes to Cloudflare's edge servers first. The GFW sees connections to Cloudflare IPs (shared by millions of sites), not the exit node directly. Blocking these IPs would cause massive collateral damage.
3. **Domain + valid TLS** — The SNI field contains `exit.example.com` with a valid Cloudflare-issued certificate. Active probing by the GFW returns a real web page, not a proxy error.

### Why WireGuard fails

WireGuard's protocol was designed for speed and simplicity, not censorship resistance:

1. **Fixed UDP port** — Traffic on port 51820 is an immediate DPI signature.
2. **Distinctive handshake** — WireGuard's Noise protocol handshake has a unique byte pattern that the GFW fingerprints trivially.
3. **No camouflage layer** — Unlike V2Ray, there is no TLS/WebSocket wrapper. The packets are obviously not HTTP(S) traffic.
4. **Static server IP** — The exit node IP is directly visible and can be blacklisted.

To make WireGuard work in China, it would need to be wrapped in an obfuscation tunnel (e.g. `udp2raw`, `wstunnel`, or Shadowsocks). This is possible but adds complexity and latency, reducing the speed advantage that is WireGuard's entire purpose.

## Previous Recommendations (implemented)

These were the original recommendations for getting V2Ray working through the GFW. All have been implemented:

1. ✅ **Real domain + TLS cert** — `exit.example.com` with Cloudflare-managed certificate.
2. ✅ **Cloudflare CDN** — Exit node is fronted by Cloudflare, hiding the real server IP.
3. ✅ **WebSocket transport** — V2Ray uses `ws` transport with a randomized path (`/qd5c9yajvpsh0q7f`).

## Potential Future Improvements

- **VLESS + REALITY** — V2Ray's newer VLESS protocol with REALITY can mimic any legitimate website's TLS fingerprint, making detection virtually impossible. Worth considering if the current setup ever gets blocked.
- **WireGuard over wstunnel** — Wrapping WireGuard UDP inside a WebSocket tunnel could restore Fast Mode functionality in China, though at the cost of some latency.