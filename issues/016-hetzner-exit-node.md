# Issue 016: Hetzner Exit Node Deployment

## Priority: HIGH

## Description
Deploy a production exit node on a Hetzner VPS to enable real-world VPN routing with a public IP address.

## Tasks
- [ ] Provision a Hetzner Cloud VPS (CX11 or CX21 sufficient)
- [ ] Install Docker and Docker Compose
- [ ] Deploy `lokiguard-exit-node` stack
- [ ] Configure firewall rules (allow WireGuard UDP/51820, API TCP/8080)
- [ ] Set up DNS record: `exit.example.com` → Hetzner VPS IP
- [ ] Configure Cloudflare DNS (user's domain)
- [ ] Test VPN connection from mobile router to Hetzner exit node
- [ ] Verify public IP changes when VPN is active

## DNS Configuration
- **Domain**: `reinmiedl.com` (managed in Cloudflare)
- **Record**: `exit.example.com` → A record pointing to Hetzner VPS IP

## Infrastructure
- **Provider**: Hetzner Cloud
- **Location**: Falkenstein (DE) or Nuremberg (DE) recommended
- **OS**: Ubuntu 22.04 LTS or Debian 12
- **Size**: CX11 minimum (1 vCPU, 2GB RAM, 20GB SSD) - ~€3.79/month

## Expected Outcome
Mobile router can connect to `exit.example.com` and obtain a public IP from the Hetzner server.

## Dependencies
- Working local VPN setup (completed ✅)
