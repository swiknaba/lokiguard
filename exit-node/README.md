# LokiGuard Exit Node

This directory contains the LokiGuard VPN exit node, deployed to `/root/apps/lokiguard` on the Hetzner server.

## Contents
*   **docker-compose.yml**: Orchestrates the services below.
*   **wireguard/**: WireGuard VPN server (high-speed UDP tunnel).
*   **v2ray/**: V2Ray (VMess) stealth VPN server (WebSocket through Cloudflare).
*   **backend/**: Ruby API (Kirei) for health checks, key exchange, and node info.
*   **nginx/camouflage/**: Static fake website served as GFW camouflage on the root domain.

## Deployment

```bash
./scripts/deploy-exit-node.sh
```

Requires the `core` infrastructure (Traefik + shared Docker network) to be deployed first.

## Hetzner

Server running on `exit.example.com` (proxied via Cloudflare).
Link to Hetzner: https://console.hetzner.com/projects/13211590/servers/118239775/overview

=> make sure to power off the machine when not using it.

Auth is via the SSH key "lokiguard" which is in 1Password: https://start.1password.com/open/i?a=PBBFARS6Q5EOXC5WXOS6TQFRMQ&v=oa7fc4gu5ka2mjpzceexnx3yoq&i=kuuz2ihw4ihjann3eygh5dwwkm&h=my.1password.com