#!/bin/bash
# start-desktop.sh — Headless remote desktop via noVNC
# Provides browser-based GUI access to the Pi for captive portal logins

DISPLAY_NUM=":1"
RESOLUTION="${DISPLAY_RESOLUTION:-1280x720}"
VNC_PORT=5900
NOVNC_PORT="${NOVNC_PORT:-6080}"

# noVNC static files location
NOVNC_WEB="/usr/share/novnc"

export DISPLAY="${DISPLAY_NUM}"

# Kill any existing instances to avoid conflicts on restart
pkill -f "Xvfb ${DISPLAY_NUM}" 2>/dev/null || true
pkill -f "x11vnc.*${DISPLAY_NUM}" 2>/dev/null || true
pkill -f "websockify.*${NOVNC_PORT}" 2>/dev/null || true
sleep 1

echo "  [Desktop] Starting virtual display (${RESOLUTION})..."
Xvfb "${DISPLAY_NUM}" -screen 0 "${RESOLUTION}x24" &
XVFB_PID=$!

# Wait for Xvfb to be ready (up to 5 seconds)
for i in $(seq 1 10); do
    if xdpyinfo -display "${DISPLAY_NUM}" >/dev/null 2>&1; then
        echo "  [Desktop] Virtual display ready"
        break
    fi
    sleep 0.5
done

if ! xdpyinfo -display "${DISPLAY_NUM}" >/dev/null 2>&1; then
    echo "  [Desktop] ERROR: Xvfb failed to start"
    exit 1
fi

echo "  [Desktop] Starting window manager (openbox)..."
openbox &
sleep 0.5

echo "  [Desktop] Starting VNC server on localhost:${VNC_PORT}..."
# -localhost: only accept connections from localhost (websockify proxies from LAN)
# -nopw: no password — security provided by hotspot WiFi password
# -shared: allow multiple viewers
# -forever: don't exit after first client disconnects
x11vnc \
  -display "${DISPLAY_NUM}" \
  -localhost \
  -nopw \
  -shared \
  -forever \
  -rfbport "${VNC_PORT}" \
  -quiet &

# Wait for x11vnc to be listening
for i in $(seq 1 10); do
    if ss -tlnp 2>/dev/null | grep -q ":${VNC_PORT}"; then
        echo "  [Desktop] VNC server ready"
        break
    fi
    sleep 0.5
done

echo "  [Desktop] Starting noVNC (websockify) on port ${NOVNC_PORT}..."
websockify \
  --web "${NOVNC_WEB}" \
  "${NOVNC_PORT}" \
  "localhost:${VNC_PORT}" &

echo "  [Desktop] Remote desktop available at http://lokiguard.local:${NOVNC_PORT}/vnc.html"
