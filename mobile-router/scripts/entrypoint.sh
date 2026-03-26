#!/bin/bash
set -e

echo "========================================"
echo "  LokiGuard Mobile Router Starting"
echo "========================================"

CONFIG_DIR="/data"
SCRIPTS_DIR="/opt/lokiguard/scripts"

# Interface Configuration (Dynamic)
# 1. Auto-detect which interface has the Default Route (Internet)
DETECTED_UPLINK=$(ip -4 route show default | awk '/default/ {print $5}' | head -n1)

if [ -n "$DETECTED_UPLINK" ]; then
    echo "  [Auto-Detect] Upstream Interface: $DETECTED_UPLINK"
    UPLINK_INTERFACE="$DETECTED_UPLINK"
    
    # 2. Assign AP to the 'other' wireless interface
    # (Assumes 2 interfaces: wlan0 and wlan1)
    if [ "$UPLINK_INTERFACE" = "wlan1" ]; then
        AP_INTERFACE="wlan0"
    elif [ "$UPLINK_INTERFACE" = "wlan0" ]; then
        AP_INTERFACE="wlan1"
    else
        # Fallback for weird names, default to wlan1 if uplink is eth0?
        AP_INTERFACE="wlan1"
    fi
    echo "  [Auto-Detect] AP Interface: $AP_INTERFACE"
else
    echo "  [Auto-Detect] No internet connection found! Using defaults."
    AP_INTERFACE="${AP_INTERFACE:-wlan1}"
    UPLINK_INTERFACE="${UPLINK_INTERFACE:-wlan0}"
fi

export AP_INTERFACE
export UPLINK_INTERFACE

# Create directories
mkdir -p /var/run/lokiguard /var/log/lokiguard "${CONFIG_DIR}"

# =============================================================================
# Step 1: Configure network interfaces
# =============================================================================
echo "[1/7] Configuring network interfaces..."

# Wait for the AP interface (USB WiFi dongle) to appear.
# After a cold boot, USB devices can take 10-30s to initialize.
AP_WAIT_MAX=60
AP_WAIT_COUNT=0
HAS_AP_IF=false

while [ "$AP_WAIT_COUNT" -lt "$AP_WAIT_MAX" ]; do
    if ip link show "$AP_INTERFACE" >/dev/null 2>&1; then
        HAS_AP_IF=true
        break
    fi
    AP_WAIT_COUNT=$((AP_WAIT_COUNT + 2))
    echo "  - Waiting for $AP_INTERFACE... (${AP_WAIT_COUNT}/${AP_WAIT_MAX}s)"
    sleep 2
done

if [ "$HAS_AP_IF" = true ]; then
    # Set up AP interface with static IP
    ip addr add "${LAN_GATEWAY}/24" dev "$AP_INTERFACE" 2>/dev/null || true
    ip link set "$AP_INTERFACE" up
    # Disable WiFi power management — prevents throughput drops on USB dongles
    iw dev "$AP_INTERFACE" set power_save off 2>/dev/null || true
    echo "  - $AP_INTERFACE: ${LAN_GATEWAY} (power save off)"
else
    echo "  - WARNING: $AP_INTERFACE interface not found after ${AP_WAIT_MAX}s."
    echo "  - WiFi hotspot will NOT be started."
fi

# =============================================================================
# Step 2: Generate hostapd config from template
# =============================================================================
echo "[2/7] Configuring WiFi hotspot..."

envsubst < /etc/hostapd/hostapd.conf.template > /etc/hostapd/hostapd.conf

# Belt-and-suspenders: ensure interface= line is never empty
# (envsubst on Alpine sometimes fails to substitute exported vars)
if grep -q '^interface=$' /etc/hostapd/hostapd.conf; then
    echo "  - WARNING: envsubst left interface= empty, patching with $AP_INTERFACE"
    sed -i "s/^interface=$/interface=${AP_INTERFACE}/" /etc/hostapd/hostapd.conf
fi

echo "  - SSID: ${WIFI_SSID}"
echo "  - Channel: ${WIFI_CHANNEL}"

# =============================================================================
# Step 3: Generate dnsmasq config from template
# =============================================================================
echo "[3/7] Configuring DHCP/DNS..."

envsubst < /etc/dnsmasq.conf.template > /etc/dnsmasq.conf

echo "  - DHCP range: ${DHCP_RANGE_START} - ${DHCP_RANGE_END}"
echo "  - DNS: ${DNS_SERVER}"

# =============================================================================
# Step 4: Start network services
# =============================================================================
echo "[4/7] Starting network services..."

# Start dnsmasq (only if we have an interface to bind to, or maybe just try anyway but it acts as local DNS)
if [ "$HAS_AP_IF" = true ]; then
    dnsmasq --conf-file=/etc/dnsmasq.conf
    echo "  - dnsmasq started"
    
    hostapd -B -i "$AP_INTERFACE" /etc/hostapd/hostapd.conf
    echo "  - hostapd started (WiFi: ${WIFI_SSID})"
else
    echo "  - Skipping dnsmasq and hostapd (no hardware interface)"
fi

# =============================================================================
# Step 5: Configure iptables (basic NAT, kill switch comes later)
# =============================================================================
echo "[5/7] Configuring firewall..."

# Do NOT flush existing rules natively because this container runs in network_mode: host
# and flushing will destroy Docker's port forwards (like PostgreSQL on 5432).
# Rely on kill-switch to manage its own chains.

# Default policies (permissive until VPN connects)
iptables -P INPUT ACCEPT
iptables -P FORWARD ACCEPT
iptables -P OUTPUT ACCEPT

if ip link show "$UPLINK_INTERFACE" >/dev/null 2>&1 && [ "$HAS_AP_IF" = true ]; then
    # Enable NAT from AP to Uplink (will be restricted when VPN starts)
    iptables -t nat -A POSTROUTING -o "$UPLINK_INTERFACE" -j MASQUERADE
    iptables -A FORWARD -i "$AP_INTERFACE" -o "$UPLINK_INTERFACE" -j ACCEPT
    iptables -A FORWARD -i "$UPLINK_INTERFACE" -o "$AP_INTERFACE" -m state --state ESTABLISHED,RELATED -j ACCEPT
    echo "  - NAT enabled"
else
    echo "  - Skipping NAT configuration (interfaces missing)"
fi

# =============================================================================
# Step 6: Start Remote Desktop (noVNC)
# =============================================================================
echo "[6/7] Starting remote desktop..."

if [ -f "${SCRIPTS_DIR}/start-desktop.sh" ]; then
    bash "${SCRIPTS_DIR}/start-desktop.sh" &
    echo "  - Remote desktop starting in background"
else
    echo "  - WARNING: start-desktop.sh not found, skipping remote desktop"
fi

# =============================================================================
# Step 7: Start web dashboard
# =============================================================================
echo "[7/7] Starting web dashboard..."

cd /app

# Ensure database exists and schema is up to date (idempotent)
echo "  - Running database setup..."
RACK_ENV=production bundle exec rake db:create 2>&1 || echo "  - WARNING: db:create failed (non-fatal)"
RACK_ENV=production bundle exec rake db:migrate 2>&1 || echo "  - WARNING: db:migrate failed (non-fatal)"

# Check if Kirei app is present
if [ -f "config/puma.rb" ]; then
    echo "  - Starting Puma using config/puma.rb"
    # We bind to 0.0.0.0 since we might not have the LAN IP
    bundle exec puma -C config/puma.rb &
elif [ -f "config.ru" ]; then
     echo "  - Starting Puma on 0.0.0.0:${DASHBOARD_PORT}"
     bundle exec puma -b "tcp://0.0.0.0:${DASHBOARD_PORT}" -e production &
else
    echo "  - WARNING: No backend application found"
    echo "  - Run 'bundle exec kirei new MobileRouterApi' to scaffold"
    # Start a dummy server so container stays alive for debugging
    python3 -m http.server "${DASHBOARD_PORT}" &
fi

# =============================================================================
# Keep container running
# =============================================================================
echo "========================================"
echo "  LokiGuard Mobile Router Ready!"
echo "  Dashboard: http://lokiguard.local"
if [ "$HAS_AP_IF" = true ]; then
    echo "  WiFi: ${WIFI_SSID}"
else
    echo "  WiFi: Disabled (Simulation Mode)"
fi
echo "  Desktop:  http://lokiguard.local:${NOVNC_PORT:-6080}"
echo "========================================"

# Save status
echo "running" > /var/run/lokiguard/status

# Start Health Check Monitor
if [ -f "${SCRIPTS_DIR}/health-check.sh" ]; then
    echo "  - Starting Health Check Monitor..."
    bash "${SCRIPTS_DIR}/health-check.sh" &
fi

# Initial Connection Attempt
if [ -f "${SCRIPTS_DIR}/failover.sh" ]; then
    echo "  - Initiating connection..."
    bash "${SCRIPTS_DIR}/failover.sh" &
fi

# Monitor processes and keep container alive
while true; do
    # Check if critical processes are running
    if [ "$HAS_AP_IF" = true ]; then
        if ! pgrep hostapd > /dev/null; then
            echo "WARNING: hostapd died, restarting..."
            hostapd -B -i "$AP_INTERFACE" /etc/hostapd/hostapd.conf
        fi
        
        if ! pgrep dnsmasq > /dev/null; then
            echo "WARNING: dnsmasq died, restarting..."
            dnsmasq --conf-file=/etc/dnsmasq.conf
        fi
    fi

    if ! pgrep x11vnc > /dev/null; then
        echo "WARNING: x11vnc died, restarting desktop..."
        bash "${SCRIPTS_DIR}/start-desktop.sh" &
    fi
    
    sleep 30
done
