# LokiGuard Scripts

## Mobile Router (Raspberry Pi)

### 1. Initial Setup

1.  **Flash SD Card**: Use **Raspberry Pi Imager** app manually.
    *   **OS**: Raspberry Pi OS Desktop (64-bit) (or Lite for faster setup)
    *   **Settings**: Hostname `lokiguard`, User `admin`, Enable SSH, Wifi credentials.
2.  **Boot**: Insert SD card and wait ~3 mins for it to connect to WiFi.
3.  **Deploy**:
    ```bash
    ./scripts/deploy-mobile-router.sh <IP_ADDRESS>
    ```
    *   Example: `./scripts/deploy-mobile-router.sh 192.168.178.34`
    *   This command is **fully automated**: it installs Docker, dependencies, transfers the image, and starts the container.
    *   *Note: First run takes 10+ mins to update system packages.*

### 2. Update Code

To update the router after making code changes:

```bash
# 1. Build new image (Mac)
./scripts/build-mobile-router.sh

# 2. Deploy update
./scripts/deploy-mobile-router.sh <IP_ADDRESS>
```
The deploy script detects Docker is already installed and just updates the container.

---

## Exit Node (Server)

### 1. Deploy / Update

```bash
./scripts/deploy-exit-node.sh
```
*   Set `EXIT_NODE_SSH_HOST` and `EXIT_NODE_API_HOST` in `scripts/.env`.
*   Builds the exit-node images on the server and waits until all services are healthy.
*   Before it changes the server, it saves `rollout-<time>` in `/root/apps/lokiguard`. The directory holds the Compose file, `.env`, image list, and volume archives. To roll back, copy `docker-compose.yml` and `.env` back and run `docker compose up -d`.
*   Then `scripts/verify-exit-node.sh` sends traffic through every subscription link. It requires Docker and `jq`.

### 2. Local Testing (Optional)

```bash
./scripts/build-exit-node.sh
```
Builds exit-node images locally to verify Dockerfile syntax.

---

## Troubleshooting

### Deployment hangs?
*   First run performs `apt-get upgrade`. On Pi Zero 2 W with Desktop OS, this can take 20+ minutes due to large packages (Chromium, etc).
*   Use **Raspberry Pi OS Lite** to significantly speed up deployment.

### WiFi not appearing?
*   Check the dashboard at http://<IP>:8080
*   Look for **WiFi AP** status.
*   Click **Restart WiFi** in Actions if it's inactive.
