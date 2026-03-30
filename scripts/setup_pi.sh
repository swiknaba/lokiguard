#!/bin/bash
set -e

#
# LokiGuard Mobile Router - Pi Setup Script
# Run this ON the Raspberry Pi to install dependencies and deploy the stack
#

GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m'

log() { echo -e "${GREEN}[SETUP]${NC} $1"; }
warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
error() { echo -e "${RED}[ERROR]${NC} $1"; exit 1; }

# Check if running on Raspberry Pi
if [ ! -f /sys/firmware/devicetree/base/model ]; then
    warn "Not running on a Raspberry Pi. Continuing anyway..."
else
    log "Running on: $(cat /sys/firmware/devicetree/base/model)"
fi

# 1. Update system
log "Updating system packages..."
sudo apt-get update
sudo apt-get upgrade -y

# 2. Install Docker
if command -v docker &> /dev/null; then
    log "Docker already installed: $(docker --version)"
else
    log "Installing Docker..."
    curl -fsSL https://get.docker.com | sudo sh
    sudo usermod -aG docker "$USER"
    log "Docker installed. You may need to log out and back in for group changes."
fi

# 3. Install docker-compose (if not included with Docker)
if command -v docker-compose &> /dev/null || docker compose version &> /dev/null; then
    log "Docker Compose available"
else
    log "Installing Docker Compose plugin..."
    sudo apt-get install -y docker-compose-plugin
fi

# 4. Install required packages for WiFi AP
log "Installing WiFi and networking tools..."
sudo apt-get install -y \
    hostapd \
    dnsmasq \
    iptables \
    wireless-tools \
    wpasupplicant \
    git \
    curl

# 5. Disable host-level dnsmasq (LokiGuard container runs its own)
# With network_mode: host, we need to prevent conflicts
log "Disabling host dnsmasq service (container will run its own)..."
sudo systemctl stop dnsmasq 2>/dev/null || true
sudo systemctl disable dnsmasq 2>/dev/null || true
log "Host dnsmasq disabled"

# 5b. Disable sshd DNS lookups (prevents SSH/SCP stalling when Pi has no internet)
log "Disabling sshd DNS lookups..."
if grep -q 'UseDNS' /etc/ssh/sshd_config; then
    sudo sed -i 's/.*UseDNS.*/UseDNS no/' /etc/ssh/sshd_config
else
    echo 'UseDNS no' | sudo tee -a /etc/ssh/sshd_config
fi

# 5c. Fix macOS locale warning over SSH (macOS Terminal passes invalid LC_CTYPE=UTF-8)
log "Disabling SSH AcceptEnv for locales to fix macOS warnings..."
sudo sed -i 's/^AcceptEnv LANG LC_\*/#AcceptEnv LANG LC_*/' /etc/ssh/sshd_config

sudo systemctl restart sshd
log "sshd configured with UseDNS no and locale fixes"

# 5d. Tell NetworkManager to leave wlan1 alone (hostapd manages it)
# Without this, NM and hostapd fight over the interface and hostapd fails.
log "Marking wlan1 as unmanaged by NetworkManager..."
sudo mkdir -p /etc/NetworkManager/conf.d
cat <<'EOF' | sudo tee /etc/NetworkManager/conf.d/lokiguard-unmanaged.conf > /dev/null
[keyfile]
unmanaged-devices=interface-name:wlan1
EOF
sudo systemctl reload NetworkManager 2>/dev/null || sudo systemctl restart NetworkManager
log "wlan1 marked as unmanaged"

# 6. Install Remote Desktop (noVNC) for captive portal logins & emergency access
log "Installing remote desktop stack..."
sudo apt-get install -y \
    xvfb \
    x11vnc \
    openbox \
    chromium-browser \
    xterm \
    fonts-noto

# Install websockify via pip (not in apt on Raspberry Pi OS)
sudo apt-get install -y python3-pip
pip3 install --break-system-packages websockify

# Download noVNC static files
NOVNC_VERSION=1.6.0
sudo mkdir -p /usr/share/novnc
curl -L -o /tmp/novnc.tar.gz \
    "https://github.com/novnc/noVNC/archive/refs/tags/v${NOVNC_VERSION}.tar.gz"
sudo tar -xzf /tmp/novnc.tar.gz -C /usr/share/novnc --strip-components=1
rm /tmp/novnc.tar.gz
log "Remote desktop packages installed"

# 7. Clone LokiGuard repo (or use existing)
LOKIGUARD_DIR="$HOME/lokiguard"
if [ -d "$LOKIGUARD_DIR" ]; then
    log "LokiGuard directory exists, pulling latest..."
    cd "$LOKIGUARD_DIR"
    git pull || warn "Could not pull latest changes"
else
    log "Cloning LokiGuard repository..."
    # @TODO(user, 2026-02-01): Update this with your actual repo URL
    git clone https://github.com/swiknaba/lokiguard.git "$LOKIGUARD_DIR" || {
        warn "Could not clone repo. Creating directory for manual copy..."
        mkdir -p "$LOKIGUARD_DIR"
    }
fi

# 8. Deploy desktop configs to host
log "Deploying remote desktop configuration..."

# Copy Openbox config
sudo mkdir -p /etc/xdg/openbox
sudo cp "$LOKIGUARD_DIR/mobile-router/config/openbox/menu.xml" /etc/xdg/openbox/menu.xml
sudo cp "$LOKIGUARD_DIR/mobile-router/config/openbox/autostart" /etc/xdg/openbox/autostart
sudo chmod +x /etc/xdg/openbox/autostart

# Copy start-desktop.sh to host
sudo mkdir -p /opt/lokiguard
sudo cp "$LOKIGUARD_DIR/mobile-router/scripts/start-desktop.sh" /opt/lokiguard/start-desktop.sh
sudo chmod +x /opt/lokiguard/start-desktop.sh

# Install systemd service for desktop
sudo cp "$LOKIGUARD_DIR/mobile-router/scripts/lokiguard-desktop.service" /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable lokiguard-desktop.service
log "Remote desktop installed — available at http://lokiguard.local:6080"

# 9. Build and run (if docker-compose.yml exists)
if [ -f "$LOKIGUARD_DIR/mobile-router/docker-compose.yml" ]; then
    log "Building mobile-router Docker image..."
    cd "$LOKIGUARD_DIR/mobile-router"

    # Copy .env if not exists
    if [ ! -f .env ] && [ -f .env.example ]; then
        cp .env.example .env
        warn "Created .env from .env.example. Please edit it with your settings."
    fi

    # Build the container
    docker compose build

    # Install systemd service for boot-time startup
    if [ -f "$LOKIGUARD_DIR/mobile-router/lokiguard.service" ]; then
        log "Installing lokiguard systemd service..."
        sudo cp "$LOKIGUARD_DIR/mobile-router/lokiguard.service" /etc/systemd/system/lokiguard.service
        sudo systemctl daemon-reload
        sudo systemctl enable lokiguard.service
        log "Systemd service enabled — containers will start on boot"
    fi

    log "To start the mobile-router, run:"
    log "  cd ~/lokiguard/mobile-router && docker compose up -d"
else
    warn "docker-compose.yml not found. Please copy the lokiguard repo to $LOKIGUARD_DIR"
fi

log "Setup complete!"
log ""
log "Next steps:"
log "  1. Edit ~/lokiguard/mobile-router/.env with your exit node settings"
log "  2. Run: cd ~/lokiguard/mobile-router && docker compose up -d"
log "  3. Access dashboard at: http://lokiguard.local"
log "  4. Access remote desktop at: http://lokiguard.local:6080"

