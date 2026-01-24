# Exit Node

This directory contains the implementation for the Exit Node, which serves as the secure gateway to the internet.

## Contents
*   **docker-compose.yml**: Orchestrates the 4 main services.
*   **wireguard/**: Configuration for the WireGuard VPN server.
*   **v2ray/**: Configuration for the V2Ray (VMess) stealth VPN server.
*   **bastion-ssh/**: A hardened SSH jump host for emergency access.
*   **backend/**: Recent Ruby API (Kirei) for health checks and key exchange.
*   **nginx/**: Reverse proxy for the Backend (HTTPS).

## Hetzner

we have a server running on "exit.example.com" which is the exit node. 
Link to Hetzner: https://console.hetzner.com/projects/13211590/servers/118239775/overview

=> make sure to power off the machine when not using it.