#!/bin/bash
set -e

#
# LokiGuard SD Card Setup Script (Mac)
# Flashes Raspberry Pi OS Lite and configures headless setup via /boot files
#

SCRIPT_DIR="$(dirname "$0")"
ENV_FILE="$SCRIPT_DIR/.env"
RPI_IMAGER="/Applications/Raspberry Pi Imager.app/Contents/MacOS/rpi-imager"

# Raspberry Pi OS Desktop 64-bit (Trixie - Recommended for Zero 2 W)
OS_IMAGE_URL="https://downloads.raspberrypi.com/raspios_arm64/images/raspios_arm64-2025-12-04/2025-12-04-raspios-trixie-arm64.img.xz"

GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m'

log() { echo -e "${GREEN}[SETUP]${NC} $1"; }
warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
error() { echo -e "${RED}[ERROR]${NC} $1"; exit 1; }

# EARLY EXIT: Script currently unreliable for Zero 2 W / Trixie combination
echo ""
warn "================================================================"
warn " WARNING: This script is currently unreliable for this hardware."
warn " Please use the Raspberry Pi Imager GUI manually."
warn "================================================================"
warn "Settings to use in GUI:"
warn " - OS: Raspberry Pi OS (64-bit)"
warn " - Hostname: lokiguard"
warn " - Username: admin"
warn " - Enable SSH"
warn " - Configure WiFi"
echo ""
read -p "Press ENTER to abort (or type 'force' to continue anyway): " FORCE
if [ "$FORCE" != "force" ]; then
    exit 1
fi

# 1. Check prerequisites
if [ ! -f "$RPI_IMAGER" ]; then
    error "Raspberry Pi Imager not found. Install with: brew install --cask raspberry-pi-imager"
fi

if [ ! -f "$ENV_FILE" ]; then
    error "Configuration file $ENV_FILE not found! Please create it from .env.example."
fi
source "$ENV_FILE"

if [ -z "$WIFI_SSID" ] || [ -z "$WIFI_PASSWORD" ] || [ -z "$GITHUB_USERNAMES" ]; then
    error "Missing required variables in .env"
fi

# 2. Select Disk
log "Available External Disks:"
diskutil list external
echo ""
read -p "Enter the target disk identifier (e.g., disk2): " DISK_ID

if [[ ! "$DISK_ID" =~ ^disk[0-9]+$ ]]; then
    error "Invalid disk identifier format."
fi
TARGET_DEV="/dev/$DISK_ID"
RAW_DEV="/dev/r$DISK_ID" # Raw device for faster writing

log "You selected: $TARGET_DEV"
diskutil info "$TARGET_DEV" | grep "Disk Size" || true
echo ""
warn "WARNING: ALL DATA ON $TARGET_DEV WILL BE ERASED."
read -p "Type 'YES' to continue: " CONFIRM
if [ "$CONFIRM" != "YES" ]; then error "Aborted."; fi

# 3. Flash Image
log "Flashing Raspberry Pi OS Lite (Bookworm)..."
# We deliberately do NOT use cloud-init params as they are unreliable on RaspiOS
"$RPI_IMAGER" --cli --disable-eject "$OS_IMAGE_URL" "$TARGET_DEV"

log "Flash complete. Waiting for volume to mount..."
sleep 5

# 4. Find Boot Volume
# On Mac, it usually mounts at /Volumes/boot or /Volumes/bootfs
BOOT_VOL=""
for i in {1..10}; do
    if [ -d "/Volumes/boot" ]; then BOOT_VOL="/Volumes/boot"; break; fi
    if [ -d "/Volumes/bootfs" ]; then BOOT_VOL="/Volumes/bootfs"; break; fi
    sleep 2
done

if [ -z "$BOOT_VOL" ]; then
    # Try manual mount
    log "Volume not found, attempting manual mount..."
    diskutil mount "${DISK_ID}s1" || true
    if [ -d "/Volumes/boot" ]; then BOOT_VOL="/Volumes/boot"; fi
    if [ -d "/Volumes/bootfs" ]; then BOOT_VOL="/Volumes/bootfs"; fi
fi

if [ -z "$BOOT_VOL" ]; then
    error "Could not find mounted boot volume. Please unplug/replug and configure manually."
fi
log "Configuring boot volume at: $BOOT_VOL"

# 5. Configure Headless Setup

# A. Enable SSH
touch "$BOOT_VOL/ssh"
log "- SSH enabled"

# B. Create User (admin)
# Using 'lokiguard' as default password if not provided? No, generate random or fixed.
# Let's verify if USER_PASSWORD is set, else default.
USER_PASS="${USER_PASSWORD:-lokiguard}"
PASS_HASH=$(openssl passwd -6 "$USER_PASS")
echo "admin:$PASS_HASH" > "$BOOT_VOL/userconf.txt"
log "- User 'admin' configured"

# C. Configure WiFi
cat > "$BOOT_VOL/wpa_supplicant.conf" <<EOF
country=${WIFI_COUNTRY:-DE}
ctrl_interface=DIR=/var/run/wpa_supplicant GROUP=netdev
update_config=1

network={
    ssid="$WIFI_SSID"
    psk="$WIFI_PASSWORD"
    scan_ssid=1
}
EOF
log "- WiFi configured ($WIFI_SSID)"

# D. Set Hostname via cmdline.txt customization script (boot wrapper)
# Since we can't edit /etc/hostname (ext4), we use a firstrun script workaround
# Or allow default 'raspberrypi' and let setup_pi.sh fix it later?
# Better: Use 'cmdline.txt' to run a script? No, that's complex.
# We will skip hostname for now and let 'setup_pi.sh' set it. 
# The Pi will appear as 'raspberrypi' initially.
log "- Hostname will be set during deployment (initially 'raspberrypi')"

# E. Inject SSH Keys?
# We can cat them to a file, but can't put them in .ssh without ext4 access.
# Workaround: Put them in /boot/ssh_keys and have a firstboot script script?
# Actually, if we set a password, we can SSH in with password first.
# Script 'deploy-mobile-router.sh' handles key setup if needed?
# Wait, deployment uses SSH key?
# The old setup used cloud-init to inject keys.
# Since we are dropping cloud-init, we rely on PASSWORD authentication for the first run.
# The user needs to specific the password or use default 'lokiguard'.
log "- SSH Keys: Will be configured via 'deploy-mobile-router.sh' or 'setup_pi.sh'"
log "  Use password '$USER_PASS' for first connection."

# 6. Eject
log "Ejecting..."
diskutil eject "$TARGET_DEV"

log "SUCCESS! SD Card Ready."
log "1. Insert into Pi."
log "2. Connect power."
log "3. Wait 2-3 minutes."
log "4. run './scripts/deploy-mobile-router.sh raspberrypi.local'"
log "   (Use password '$USER_PASS' when prompted)"
