# Helper Scripts

This directory contains utility scripts to help manage and provision the LokiGuard system.

## `setup_sd_card.sh`

A macOS script to automatically provision an SD card for a headless Raspberry Pi Zero 2 W running Alpine Linux.

### Features
*   **Automatic Downloading**: Fetches the specified Alpine Linux image.
*   **Safe Flashing**: Uses `dd` to write the image to the SD card (requires `sudo`).
*   **Headless Configuration**: Injects a custom `apkovl` overlay to:
    *   Configure Wi-Fi connection.
    *   Enable SSH server.
    *   Inject authorized SSH keys from GitHub.

### Prerequisites
*   macOS
*   `curl`, `diskutil`, `tar`, `gzip` (standard on macOS)
*   `sudo` privileges

### Configuration
Create a `.env` file in this directory based on `.env.example`:

```bash
cp .env.example .env
```

**Required Variables:**
*   `WIFI_SSID`: Name of the initial Wi-Fi network for the Pi to connect to.
*   `WIFI_PASSWORD`: Password for the Wi-Fi network.
*   `GITHUB_USERNAMES`: Space-separated list of GitHub usernames. The script will fetch public keys from `github.com/<username>.keys` and add them to `root`'s `authorized_keys`.

### Usage

1.  Insert your SD card into your Mac.
2.  Run the script:
    ```bash
    ./setup_sd_card.sh
    ```
3.  Follow the prompts to select the correct disk identifier (e.g., `disk2`).
4.  Confirm the operation (Type `YES`).
5.  Wait for the flashing and overlay installation to complete.
6.  Insert the SD card into the Pi and power on.

***

*Note: Always verify the disk identifier carefully to avoid data loss.*
