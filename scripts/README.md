# LokiGuard Scripts

This directory contains scripts for provisioning and deploying LokiGuard to a Raspberry Pi.

## Quick Start

```bash
# 1. Configure your settings
cp .env.example .env
# Edit .env with your WiFi credentials and GitHub username

# 2. Flash the SD card (on your Mac)
sudo ./setup_sd_card.sh

# 3. Boot the Pi and wait for it to connect to WiFi

# 4. Deploy the LokiGuard code to the Pi
./deploy.sh 192.168.178.81  # or lokiguard.local

# 5. SSH into the Pi and install dependencies
ssh admin@192.168.178.81
./lokiguard/scripts/setup_pi.sh

# 6. Start the mobile-router
cd ~/lokiguard/mobile-router
docker compose up -d
```

---

## Scripts Overview

### `setup_sd_card.sh` (run on Mac)

Provisions an SD card with Raspberry Pi OS Lite using the `rpi-imager` CLI.

**Features:**
- Flashes Raspberry Pi OS Lite (64-bit)
- Configures WiFi connection via cloud-init
- Injects SSH keys from GitHub profiles
- Sets hostname to `lokiguard`
- Configures timezone (Europe/Berlin) and keyboard (de)

**Prerequisites:**
- macOS
- Raspberry Pi Imager installed: `brew install --cask raspberry-pi-imager`

**Configuration (`.env`):**
```bash
WIFI_SSID=YourWiFiNetwork
WIFI_PASSWORD=YourPassword
WIFI_COUNTRY=DE
GITHUB_USERNAMES="yourusername"
```

---

### `deploy.sh` (run on Mac)

Syncs the LokiGuard codebase to the Raspberry Pi using `rsync`.
Also sets up the GitHub deploy key if 1Password CLI is available.

**Usage:**
```bash
./deploy.sh                    # Uses lokiguard.local
./deploy.sh 192.168.178.81     # Use specific IP
```

**Manual Deploy Key Setup:**

If the 1Password CLI (`op`) is not installed or fails, manually copy the deploy key:

```bash
# 1. Get the deploy key from 1Password:
#    https://start.1password.com/open/i?a=PBBFARS6Q5EOXC5WXOS6TQFRMQ&v=oa7fc4gu5ka2mjpzceexnx3yoq&i=kuuz2ihw4ihjann3eygh5dwwkm&h=my.1password.com

# 2. Save the private key to a local file
echo "-----BEGIN OPENSSH PRIVATE KEY-----
...paste key here...
-----END OPENSSH PRIVATE KEY-----" > lokiguard_deploy_key

# 3. Copy to Pi
chmod 600 lokiguard_deploy_key
scp lokiguard_deploy_key admin@192.168.178.81:~/.ssh/

# 4. Configure SSH on Pi
ssh admin@192.168.178.81 << 'EOF'
chmod 600 ~/.ssh/lokiguard_deploy_key
cat >> ~/.ssh/config << 'SSHCONFIG'
Host github.com
    HostName github.com
    User git
    IdentityFile ~/.ssh/lokiguard_deploy_key
    IdentitiesOnly yes
SSHCONFIG
EOF

# 5. Test access
ssh admin@192.168.178.81 "ssh -T git@github.com"
```

---

### `setup_pi.sh` (run on Pi)

Installs all dependencies on the Raspberry Pi.

**What it installs:**
- Docker
- Docker Compose
- hostapd, dnsmasq (for WiFi AP)
- WireGuard tools

**Usage:**
```bash
ssh admin@lokiguard.local
./setup_pi.sh
```

---

### `entrypoint.sh`

The Docker container entrypoint for the mobile-router. Used internally by the Dockerfile.

---

## Troubleshooting

### Can't SSH into Pi
1. Check if the Pi is on the network (look in your router's DHCP table)
2. Verify you're using the correct username (`admin`, not `pi`)
3. Make sure your SSH key was uploaded correctly

### Pi won't boot
1. Try flashing again with Raspberry Pi Imager GUI to verify hardware works
2. Check if the green LED blinks (kernel loading) vs stays solid (boot failure)
3. Connect a monitor via mini-HDMI to see boot messages

### WiFi not connecting
1. Verify SSID and password in `.env`
2. Check `WIFI_COUNTRY` matches your region (DE, US, etc.)
3. Make sure you're using 2.4GHz WiFi (Pi Zero 2 W doesn't support 5GHz)
