# WireGuard Server

Configuration for the WireGuard Layer 3 VPN server.

## Contents
*   **Dockerfile**: Custom build instructions if needed.
*   **wg0.conf.template**: Template for the server configuration.
*   **entrypoint.sh**: Script to generate keys and start the interface.
*   **Persistent Storage**: Volume definitions for storing private keys.

See the [VPN key hardening guide](../../docs/vpn-key-hardening.md) to add and remove Fast peers.
