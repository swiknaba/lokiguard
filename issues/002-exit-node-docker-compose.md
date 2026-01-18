# Exit Node Docker Compose Setup

## Description
Create Docker Compose configuration for exit nodes with 4 containers: WireGuard server, V2Ray server, SSH bastion, and API controller.

## Acceptance Criteria
- [x] Create `docker-compose.yml` for exit nodes
- [x] Configure WireGuard server container on port 51820/udp
- [x] Configure V2Ray server container with VMess on ports 443/tcp and 8443/udp (mKCP)
- [x] Configure SSH bastion container on port 2222/tcp (see #017 for details)
- [x] Create Ruby API controller service with health endpoints
- [x] Optional nginx reverse proxy for HTTPS termination of API
- [x] All containers configured with `restart: always`
- [x] Proper networking between containers
- [x] Volume mounts for persistent configuration

## Technical Requirements

### WireGuard Server
- Alpine Linux base image
- Expose port 51820/udp
- Generate server keys on first run
- Persistent config volume
- High-speed, low-latency Layer 3 routing

### V2Ray Server
- Support VMess protocol
- TLS/WebSocket termination (port 443) - looks like HTTPS traffic
- mKCP over UDP (port 8443) - looks like game/video traffic
- Auto-generate UUID on first run
- Censorship-resistant obfuscation options

### SSH Bastion (Details in #017)
- Hardened SSH server on non-default port (2222)
- Key-based authentication only
- Used for emergency access and maintenance
- Fail2ban protection

### API Controller (Ruby)
- Kirei framework
- Endpoints: `/healthz`, `/public-key`, `/node-info`
- Alpine Ruby base image
- Environment variable configuration
- Optional: nginx reverse proxy for HTTPS

## Files to Create
- `exit-node/docker-compose.yml`
- `exit-node/wireguard/Dockerfile`
- `exit-node/v2ray/Dockerfile`
- `exit-node/bastion-ssh/Dockerfile` (see #017)
- `exit-node/api-controller/Gemfile`
- `exit-node/api-controller/app.rb` (basic structure)
- `exit-node/nginx/nginx.conf` (optional)

## Dependencies
- Issue #001 (Project Structure Setup)

## Priority
High

## Labels
`enhancement`, `docker`, `infrastructure`, `phase-1`
