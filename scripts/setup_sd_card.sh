#!/bin/bash
set -e

#
# LokiGuard SD Card Setup Script
# Uses Raspberry Pi Imager CLI to flash Raspberry Pi OS Lite with pre-configuration
#

SCRIPT_DIR="$(dirname "$0")"
ENV_FILE="$SCRIPT_DIR/.env"
RPI_IMAGER="/Applications/Raspberry Pi Imager.app/Contents/MacOS/rpi-imager"

# Raspberry Pi OS Lite 64-bit URL (from rpi-imager's OS list)
# This is the "headless" version without desktop
OS_IMAGE_URL="https://downloads.raspberrypi.com/raspios_lite_arm64/images/raspios_lite_arm64-2025-12-04/2025-12-04-raspios-trixie-arm64-lite.img.xz"

# Colors
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m'

log() { echo -e "${GREEN}[SETUP]${NC} $1"; }
warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
error() { echo -e "${RED}[ERROR]${NC} $1"; exit 1; }

# 1. Check for rpi-imager
if [ ! -f "$RPI_IMAGER" ]; then
    error "Raspberry Pi Imager not found. Install with: brew install --cask raspberry-pi-imager"
fi

# 2. Load Configuration
if [ -f "$ENV_FILE" ]; then
    log "Loading configuration from $ENV_FILE"
    source "$ENV_FILE"
else
    error "Configuration file $ENV_FILE not found! Please create it from .env.example."
fi

if [ -z "$WIFI_SSID" ] || [ -z "$WIFI_PASSWORD" ] || [ -z "$GITHUB_USERNAMES" ]; then
    error "Missing required variables in .env (WIFI_SSID, WIFI_PASSWORD, GITHUB_USERNAMES)"
fi

# 3. Fetch SSH keys from GitHub
log "Fetching SSH keys from GitHub..."
SSH_KEYS=""
for usr in $GITHUB_USERNAMES; do
    KEYS=$(curl -s "https://github.com/$usr.keys")
    if [ -n "$KEYS" ]; then
        log "Fetched keys for $usr"
        SSH_KEYS="$SSH_KEYS$KEYS
"
    else
        warn "No keys found for GitHub user: $usr"
    fi
done

if [ -z "$SSH_KEYS" ]; then
    error "No SSH keys fetched. Cannot proceed without SSH access."
fi

# 4. Create firstrun.sh script
# This script runs on first boot to configure the system
log "Creating first-run configuration script..."
FIRSTRUN_SCRIPT=$(mktemp)
cat > "$FIRSTRUN_SCRIPT" <<'FIRSTRUNEOF'
#!/bin/bash
set -e

# Wait for network
sleep 5

# Set hostname
hostnamectl set-hostname lokiguard

# Install Docker (for mobile-router stack)
curl -fsSL https://get.docker.com | sh
usermod -aG docker admin

# Enable SSH (should already be enabled, but ensure it)
systemctl enable ssh
systemctl start ssh

# Clean up
rm -f /boot/firmware/firstrun.sh
FIRSTRUNEOF

# 5. Select Disk
log "Available External Disks:"
diskutil list external

echo ""
read -p "Enter the target disk identifier (e.g., disk2): " DISK_ID

if [[ ! "$DISK_ID" =~ ^disk[0-9]+$ ]]; then
    error "Invalid disk identifier format. Should be like 'disk2'."
fi

TARGET_DEV="/dev/$DISK_ID"

log "You selected: $TARGET_DEV"
diskutil info "$TARGET_DEV" | grep "Device / Media Name" || true
diskutil info "$TARGET_DEV" | grep "Disk Size" || true

echo ""
warn "WARNING: ALL DATA ON $TARGET_DEV WILL BE ERASED PERMANENTLY."
read -p "Are you absolutely sure? Type 'YES' to continue: " CONFIRM
if [ "$CONFIRM" != "YES" ]; then
    rm -f "$FIRSTRUN_SCRIPT"
    error "Aborted by user."
fi

# 6. Create cloud-init user-data for customization
log "Creating cloud-init configuration..."
USERDATA_FILE=$(mktemp)
cat > "$USERDATA_FILE" <<EOF
#cloud-config
hostname: lokiguard
manage_etc_hosts: true

# Locale and timezone
timezone: Europe/Berlin
locale: de_DE.UTF-8
keyboard:
  layout: de

users:
  - name: admin
    groups: sudo,docker
    shell: /bin/bash
    sudo: ALL=(ALL) NOPASSWD:ALL
    lock_passwd: true
    ssh_authorized_keys:
$(echo "$SSH_KEYS" | sed 's/^/      - /')

# Enable SSH
ssh_pwauth: false

# Run commands on first boot
runcmd:
  - systemctl enable ssh
  - systemctl start ssh
EOF

# 7. Create network-config for WiFi
NETCONFIG_FILE=$(mktemp)
cat > "$NETCONFIG_FILE" <<EOF
version: 2
wifis:
  wlan0:
    dhcp4: true
    optional: true
    access-points:
      "$WIFI_SSID":
        password: "$WIFI_PASSWORD"
EOF

# 8. Flash with rpi-imager CLI
log "Flashing Raspberry Pi OS Lite to $TARGET_DEV..."
log "This may take a few minutes..."

"$RPI_IMAGER" --cli \
    --disable-eject \
    --cloudinit-userdata "$USERDATA_FILE" \
    --cloudinit-networkconfig "$NETCONFIG_FILE" \
    "$OS_IMAGE_URL" \
    "$TARGET_DEV"

# 9. Cleanup temp files
rm -f "$FIRSTRUN_SCRIPT" "$USERDATA_FILE" "$NETCONFIG_FILE"

# 10. Eject
log "Ejecting disk..."
diskutil eject "$TARGET_DEV" || true

log "SUCCESS! The SD card is ready."
log "Insert it into your Raspberry Pi Zero 2 W."
log "It should connect to '$WIFI_SSID' and be accessible via SSH."
log "Try: ssh admin@lokiguard.local"
