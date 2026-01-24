#!/bin/bash
set -e

# Configuration - TARBALL METHOD (per Alpine Wiki)
# Using armv7 for better Pi Zero 2 W compatibility
ALPINE_URL="https://dl-cdn.alpinelinux.org/alpine/v3.23/releases/armv7/alpine-rpi-3.23.2-armv7.tar.gz"
TARBALL_NAME="alpine-rpi-3.23.2-armv7.tar.gz"
SCRIPT_DIR="$(dirname "$0")"
ENV_FILE="$SCRIPT_DIR/.env"

# Colors
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m'

log() { echo -e "${GREEN}[SETUP]${NC} $1"; }
warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
error() { echo -e "${RED}[ERROR]${NC} $1"; exit 1; }

# 1. Load Configuration
if [ -f "$ENV_FILE" ]; then
    log "Loading configuration from $ENV_FILE"
    source "$ENV_FILE"
else
    error "Configuration file $ENV_FILE not found! Please create it from .env.example."
fi

if [ -z "$WIFI_SSID" ] || [ -z "$WIFI_PASSWORD" ] || [ -z "$GITHUB_USERNAMES" ]; then
    error "Missing required variables in .env (WIFI_SSID, WIFI_PASSWORD, GITHUB_USERNAMES)"
fi

# 2. Select Disk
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
diskutil info "$TARGET_DEV" | grep "Disk Size" || diskutil info "$TARGET_DEV" | grep "Total Size" || true

echo ""
warn "WARNING: ALL DATA ON $TARGET_DEV WILL BE ERASED PERMANENTLY."
read -p "Are you absolutely sure? Type 'YES' to continue: " CONFIRM
if [ "$CONFIRM" != "YES" ]; then
    error "Aborted by user."
fi

# 3. Format Disk (FAT32 MBR)
log "Formatting disk to FAT32 (MBR)..."
diskutil eraseDisk FAT32 PIBOOT MBRFormat "$TARGET_DEV"

# 4. Download Alpine Tarball
if [ ! -f "$TARBALL_NAME" ]; then
    log "Downloading Alpine Linux Tarball..."
    curl -L -o "$TARBALL_NAME" "$ALPINE_URL"
else
    log "Using cached Alpine tarball: $TARBALL_NAME"
fi

# 5. Determine Mount Point
MOUNT_POINT="/Volumes/PIBOOT"
if [ ! -d "$MOUNT_POINT" ]; then
    log "Waiting for disk to mount..."
    sleep 3
fi

if [ ! -d "$MOUNT_POINT" ]; then
    error "Mount point $MOUNT_POINT not found. Format might have failed."
fi

log "Installing Alpine to $MOUNT_POINT..."
tar -xzf "$TARBALL_NAME" -C "$MOUNT_POINT" --no-same-owner

# 6. Create usercfg.txt (headless Pi Zero W config per Alpine wiki)
log "Creating usercfg.txt for headless operation..."
cat > "$MOUNT_POINT/usercfg.txt" <<EOF
# Headless Pi Zero 2 W configuration
gpu_mem=16
enable_uart=1
dtparam=audio=off
EOF

# 7. Create Configuration Overlay
log "Creating configuration overlay..."
OVERLAY_TMP=$(mktemp -d)
WORK_DIR="$OVERLAY_TMP/overlay"
mkdir -p "$WORK_DIR/etc/network"
mkdir -p "$WORK_DIR/etc/wpa_supplicant"
mkdir -p "$WORK_DIR/root/.ssh"
mkdir -p "$WORK_DIR/etc/runlevels/default"
mkdir -p "$WORK_DIR/etc/runlevels/boot"

# Networking - use wpa-conf directive
cat > "$WORK_DIR/etc/network/interfaces" <<EOF
auto lo
iface lo inet loopback

auto wlan0
iface wlan0 inet dhcp
    pre-up wpa_supplicant -B -i wlan0 -c /etc/wpa_supplicant/wpa_supplicant.conf
    post-down killall -q wpa_supplicant || true
EOF

# WPA Supplicant config
cat > "$WORK_DIR/etc/wpa_supplicant/wpa_supplicant.conf" <<EOF
country=${WIFI_COUNTRY:-DE}
ctrl_interface=DIR=/var/run/wpa_supplicant GROUP=netdev
update_config=1

network={
    ssid="$WIFI_SSID"
    psk="$WIFI_PASSWORD"
    key_mgmt=WPA-PSK
}
EOF

# SSH Keys (same pattern as your entrypoint.sh)
log "Fetching SSH keys from GitHub..."
AUTHORIZED_KEYS=""
for usr in $GITHUB_USERNAMES; do
    KEYS=$(curl -s "https://github.com/$usr.keys")
    KEY_COUNT=$(echo "$KEYS" | wc -w | xargs)
    log "Fetched $KEY_COUNT keys for user '$usr'"
    
    if [ -n "$KEYS" ]; then
        # Alpine/POSIX compliant way (from your entrypoint.sh)
        comment="# github.com/$usr"
        keys_block="$comment
$KEYS

"
        AUTHORIZED_KEYS="${AUTHORIZED_KEYS}${keys_block}"
    else
        warn "No keys found for GitHub user: $usr"
    fi
done

if [ -n "$AUTHORIZED_KEYS" ]; then
    echo "$AUTHORIZED_KEYS" > "$WORK_DIR/root/.ssh/authorized_keys"
    chmod 700 "$WORK_DIR/root/.ssh"
    chmod 600 "$WORK_DIR/root/.ssh/authorized_keys"
    log "SSH keys written to authorized_keys"
else
    warn "No SSH keys were added! You won't be able to log in."
fi

# Enable Services (per Alpine wiki for Pi Zero W)
# sshd -> default (port 22 open)
ln -s /etc/init.d/sshd "$WORK_DIR/etc/runlevels/default/sshd"

# networking -> boot (will start after wpa_supplicant due to dependencies)
ln -s /etc/init.d/networking "$WORK_DIR/etc/runlevels/boot/networking"

# Pack Overlay
log "Packing overlay..."
CUR_DIR=$(pwd)
cd "$WORK_DIR"
tar -czf "$OVERLAY_TMP/headless.apkovl.tar.gz" *
cd "$CUR_DIR"

# Copy Overlay to SD Card
log "Installing overlay to SD card..."
cp "$OVERLAY_TMP/headless.apkovl.tar.gz" "$MOUNT_POINT/"

# Cleanup
rm -rf "$OVERLAY_TMP"

# 8. Unmount
log "Unmounting..."
diskutil unmountDisk force "$TARGET_DEV" || true

log "SUCCESS! The SD card is ready."
log "Insert it into your Raspberry Pi Zero 2 W."
log "It should connect to '$WIFI_SSID' and be accessible via SSH."
log "Try: ssh root@<IP_ADDRESS>"
