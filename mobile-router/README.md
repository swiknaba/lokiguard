# Mobile Router

This directory contains the implementation for the Mobile Router (Raspberry Pi), which connects to untrusted networks and tunnels traffic.

## Contents
*   **docker-compose.yml**: Defines the single monolithic container.
*   **Dockerfile**: Builds the Alpine-based router image.
*   **config/**: Configuration files for network services (hostapd, dnsmasq, etc.).
*   **backend/**: The Ruby-based (Kirei) API application.
*   **frontend/**: The Vue.js or HTML/JS user interface.
*   **scripts/**: Startup scripts and utilities (e.g., connection managers).
