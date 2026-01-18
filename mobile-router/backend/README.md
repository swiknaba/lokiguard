# Mobile Router Backend

The Kirei-based Ruby application serving the API for the dashboard.

## Responsibilities
*   **System Control**: Helper to invoke `iptables`, `wg`, `v2ray` commands locally.
*   **Status Reporting**: Provide current connection status, IP, and throughput stats.
*   **Configuration**: Write to `wpa_supplicant.conf` or VPN config files.
*   **API**: REST/JSON API consumed by the Frontend.

## Stack
*   **Language**: Ruby
*   **Framework**: Kirei
*   **Server**: Falcon / Puma (TBD)
