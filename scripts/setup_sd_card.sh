#!/bin/bash
set -e

# Configuration
ALPINE_URL="https://dl-cdn.alpinelinux.org/alpine/v3.23/releases/aarch64/alpine-rpi-3.23.2-aarch64.img.gz"
IMG_NAME="alpine-rpi-3.23.2-aarch64.img.gz"
SCRIPT_DIR="$(dirname "$0")"
ENV_FILE="$SCRIPT_DIR/.env"

# Colors
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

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
RAW_TARGET_DEV="/dev/r$DISK_ID"

log "You selected: $TARGET_DEV"
diskutil info "$TARGET_DEV" | grep "Device / Media Name"
diskutil info "$TARGET_DEV" | grep "Total Size"

echo ""
warn "WARNING: ALL DATA ON $TARGET_DEV WILL BE ERASED PERMANENTLY."
read -p "Are you absolutely sure? Type 'YES' to continue: " CONFIRM
if [ "$CONFIRM" != "YES" ]; then
    error "Aborted by user."
fi

# 3. Download Alpine
if [ ! -f "$IMG_NAME" ]; then
    log "Downloading Alpine Linux..."
    curl -L -o "$IMG_NAME" "$ALPINE_URL"
else
    log "Using cached Alpine image: $IMG_NAME"
fi

# 4. Flash Image
log "Unmounting disk..."
diskutil unmountDisk "$TARGET_DEV" || true

log "Flashing image to SD card (this requires sudo)..."
# Using gzip -dc to decompress on the fly and dd to write
gzip -dc "$IMG_NAME" | sudo dd of="$RAW_TARGET_DEV" bs=4m status=progress

log "Flashing complete. Remounting..."
# Eject and remount to ensure the OS sees the new partitions
diskutil eject "$TARGET_DEV"
sleep 2
# Try to mount. The first partition usually auto-mounts on macOS, but we force it if not.
# Alpine image partition 1 is FAT32 (boot).
diskutil mountCheck="$TARGET_DEV"s1 || diskutil mount "${DISK_ID}s1"

# Find the mount point
# diskutil info provides a cleaner way to get the specific mount point, handling spaces better.
MOUNT_POINT=$(diskutil info "${DISK_ID}s1" | grep "Mount Point" | sed 's/.*Mount Point: *//')

if [ -z "$MOUNT_POINT" ]; then
    # Fallback: check if it's mounted at all
    warn "Partition ${DISK_ID}s1 does not seem to be mounted. Attempting to mount..."
    diskutil mount "${DISK_ID}s1"
    MOUNT_POINT=$(diskutil info "${DISK_ID}s1" | grep "Mount Point" | sed 's/.*Mount Point: *//')
fi

if [ -z "$MOUNT_POINT" ]; then
    warn "Could not automatically detect mount point. Please specify where the SD card boot partition is mounted."
    read -p "Mount point (e.g. /Volumes/NO NAME): " MOUNT_POINT
fi

log "SD Card mounted at: $MOUNT_POINT"

# 5. Create Configuration Overlay
log "Creating configuration overlay..."
OVERLAY_TMP=$(mktemp -d)
WORK_DIR="$OVERLAY_TMP/overlay"
mkdir -p "$WORK_DIR/etc/network"
mkdir -p "$WORK_DIR/etc/wpa_supplicant"
mkdir -p "$WORK_DIR/etc/ssh"
mkdir -p "$WORK_DIR/root/.ssh"
mkdir -p "$WORK_DIR/etc/runlevels/default"
mkdir -p "$WORK_DIR/etc/runlevels/boot"

# Networking
cat > "$WORK_DIR/etc/network/interfaces" <<EOF
auto lo
iface lo inet loopback

auto wlan0
iface wlan0 inet dhcp
EOF

cat > "$WORK_DIR/etc/wpa_supplicant/wpa_supplicant.conf" <<EOF
country=US
ctrl_interface=DIR=/var/run/wpa_supplicant GROUP=netdev
update_config=1

network={
    ssid="$WIFI_SSID"
    psk="$WIFI_PASSWORD"
}
EOF

# SSH Keys
log "Fetching SSH keys..."
ALL_KEYS=""
for user in $GITHUB_USERNAMES; do
    log "Creating keys for $user..."
    KEYS=$(curl -s "https://github.com/$user.keys")
    if [ -n "$KEYS" ]; then
        ALL_KEYS="$ALL_KEYS
# GitHub user: $user
$KEYS"
    else
        warn "No keys found for GitHub user: $user"
    fi
done

if [ -n "$ALL_KEYS" ]; then
    echo "$ALL_KEYS" > "$WORK_DIR/root/.ssh/authorized_keys"
    chmod 700 "$WORK_DIR/root/.ssh"
    chmod 600 "$WORK_DIR/root/.ssh/authorized_keys"
else
    warn "No SSH keys were added! You won't be able to log in."
fi

# Enable Services (Symlinks)
# In an overlay, we simulate the /etc structure.
# Alpine uses openrc. Enabling a service is usually `rc-update add`, which creates symlinks.
# We create these symlinks manually in the overlay.

# sshd -> default
ln -s /etc/init.d/sshd "$WORK_DIR/etc/runlevels/default/sshd"
# wpa_supplicant -> boot (needs to be early for network) or default? Usually boot for wireless.
# Let's put wpa_supplicant in boot to ensure it's up for networking
ln -s /etc/init.d/wpa_supplicant "$WORK_DIR/etc/runlevels/boot/wpa_supplicant"
# networking -> boot
ln -s /etc/init.d/networking "$WORK_DIR/etc/runlevels/boot/networking"

# Pack Overlay
log "Packing overlay..."
CUR_DIR=$(pwd)
cd "$WORK_DIR"
tar -czf "$OVERLAY_TMP/localhost.apkovl.tar.gz" *
cd "$CUR_DIR"

# Copy to SD Card
log "Installing overlay to SD card..."
cp "$OVERLAY_TMP/localhost.apkovl.tar.gz" "$MOUNT_POINT/"

# Basic cleanup
rm -rf "$OVERLAY_TMP"

# 6. Safety Check
if [ -f "$MOUNT_POINT/localhost.apkovl.tar.gz" ]; then
    log "Overlay successfully installed."
else
    error "Failed to copy overlay file!"
fi

# 7. Unmount
log "Unmounting..."
diskutil unmountDisk "$TARGET_DEV"

log "SUCCESS! The SD card is ready."
log "Insert it into your Raspberry Pi Zero 2 W."
log "It should connect to '$WIFI_SSID' and be accessible via SSH."
log "Try: ssh root@<IP_ADDRESS>"

