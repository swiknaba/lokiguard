This is a classic **Great Firewall (GFW)** issue. Here's what's happening and how to fix it:

### Why it doesn't work in China

**WireGuard (Fast mode):** Almost certainly blocked. The GFW identifies WireGuard's distinctive UDP packet headers via Deep Packet Inspection (DPI) and drops/throttles the traffic. The handshake may partially complete (showing "connected") but actual data is silently dropped.

**V2Ray (Stealth mode):** Your current V2Ray config has several tells that make it detectable:

1. **`serverName` is the raw IP (`46.224.234.91`)** — real HTTPS traffic almost never uses a bare IP in the TLS SNI field. This is a DPI red flag.
2. **`allowInsecure: true`** — the exit node is using a self-signed cert. The GFW can detect invalid/self-signed TLS certificates.
3. **No website camouflage** — the V2Ray port doesn't serve a real website. The GFW probes suspected proxy endpoints; if it connects and doesn't get a normal webpage back, it blacklists the IP.

### What to fix (in priority order)

1. **Get a real domain + TLS cert** for the exit node — use a proper domain (e.g., `exit.example.com`) with a Let's Encrypt certificate. This makes the TLS connection look legitimate.

2. **Add nginx camouflage** — serve a real website on the same port (443). Nginx should reverse-proxy the WebSocket path (`/qd5c9yajvpsh0q7f`) to V2Ray and serve a normal site for all other requests. If the GFW probes the domain, it sees a real website.

3. **Use Cloudflare CDN** — put Cloudflare in front of the exit node. This hides your server's real IP and makes the traffic look like normal Cloudflare HTTPS. The GFW is reluctant to block Cloudflare because it would break millions of legitimate websites.

4. **Consider VLESS + REALITY** — if you want the strongest anti-detection, V2Ray's newer VLESS protocol with REALITY (instead of standard TLS) can mimic any legitimate website's TLS fingerprint, making it virtually undetectable.

Want me to implement any of these? The quickest win would be **option 1 + 2** (proper TLS + nginx camouflage), which should be enough to get through the GFW in most cases.