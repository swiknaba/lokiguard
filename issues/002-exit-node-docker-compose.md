# Exit Node Docker Compose Setup

## Description
Create Docker Compose configuration for exit nodes with WireGuard server, V2Ray server, API controller, and nginx reverse proxy.

## Acceptance Criteria
- [ ] Create `docker-compose.yml` for exit nodes
- [ ] Configure WireGuard server container on port 51820/udp
- [ ] Configure V2Ray server container with VMess on ports 443/tcp and 8443/udp
- [ ] Set up nginx reverse proxy for HTTPS termination
- [ ] Create Ruby API controller service with health endpoints
- [ ] All containers configured with `restart: always`
- [ ] Proper networking between containers
- [ ] Volume mounts for persistent configuration

## Technical Requirements

### WireGuard Server
- Alpine Linux base image
- Expose port 51820/udp
- Generate server keys on first run
- Persistent config volume

### V2Ray Server
- Support VMess protocol
- TLS termination (port 443)
- UDP support (port 8443)
- Auto-generate UUID on first run

### API Controller (Ruby)
- Kirei framework
- Endpoints: `/healthz`, `/public-key`, `/node-info`
- Alpine Ruby base image
- Environment variable configuration

### Nginx
- Reverse proxy for API controller
- HTTPS termination
- Let's Encrypt certificate support (future)

## Files to Create
- `exit-node/docker-compose.yml`
- `exit-node/nginx/nginx.conf`
- `exit-node/wireguard/Dockerfile`
- `exit-node/v2ray/Dockerfile`
- `exit-node/api-controller/Gemfile`
- `exit-node/api-controller/app.rb` (basic structure)

## Dependencies
- Issue #001 (Project Structure Setup)

## Priority
High

## Labels
`enhancement`, `docker`, `infrastructure`, `phase-1`
