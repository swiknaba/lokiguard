# VNC Remote Desktop — Migrate to Host OS

## Description

Move the noVNC remote desktop stack from inside the Docker container to the **host Raspberry Pi OS**. This gives access to the full system (NetworkManager, `docker` CLI, `iptables`, etc.) rather than just a sandboxed Alpine container with Chromium.

## Why Move to the Host?

| | Container VNC (current) | Host VNC (proposed) |
|---|---|---|
| Captive portal login | ✅ Works (network_mode:host) | ✅ Works |
| Emergency WiFi fix (nmcli) | ❌ Not available | ✅ Full access |
| Docker container management | ❌ Not available | ✅ `docker logs`, `restart`, etc. |
| iptables debugging | ❌ Not available | ✅ Full access |
| System logs (journalctl) | ❌ Not available | ✅ Full access |
| Survives container crash | ❌ Dies with container | ✅ Independent |
| Terminal emulators | ❌ None installed | ✅ System terminal |

## Current Architecture (Container)

```
Docker Container (lokiguard-router)
├── Xvfb :1
├── openbox
├── x11vnc → localhost:5900
├── websockify → 0.0.0.0:6080
└── chromium-browser
```

## Proposed Architecture (Host)

```
Raspberry Pi Host OS
├── Xvfb :1
├── openbox (with custom menu.xml)
├── x11vnc → localhost:5900
├── websockify → 0.0.0.0:6080
├── chromium-browser
└── systemd service: lokiguard-desktop.service
    └── auto-start on boot, restart on failure

Docker Container (lokiguard-router)
└── (no desktop components)
```

## Implementation

### 1. Add VNC to `setup_pi.sh` (Post-Install Script)

The Pi is flashed using **Raspberry Pi Imager** which gives us a base Raspberry Pi OS.
After first boot, `setup_pi.sh` runs to install dependencies. Add VNC here:

```bash
# 7. Install Remote Desktop (noVNC) for captive portal logins & emergency access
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

# Copy Openbox config
sudo mkdir -p /etc/xdg/openbox
sudo cp "$LOKIGUARD_DIR/mobile-router/config/openbox/menu.xml" /etc/xdg/openbox/menu.xml
sudo cp "$LOKIGUARD_DIR/mobile-router/config/openbox/autostart" /etc/xdg/openbox/autostart
sudo chmod +x /etc/xdg/openbox/autostart

# Install systemd service
sudo cp "$LOKIGUARD_DIR/scripts/lokiguard-desktop.service" /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable lokiguard-desktop.service
log "Remote desktop installed — available at http://lokiguard.local:6080"
```

### 2. Create `scripts/lokiguard-desktop.service`

```ini
[Unit]
Description=LokiGuard Remote Desktop (noVNC)
After=network.target

[Service]
Type=simple
ExecStart=/opt/lokiguard/start-desktop.sh
Restart=always
RestartSec=5
Environment=DISPLAY=:1
Environment=DISPLAY_RESOLUTION=1280x720
Environment=NOVNC_PORT=6080

[Install]
WantedBy=multi-user.target
```

### 3. Move `start-desktop.sh` to the Host

Copy the existing `mobile-router/scripts/start-desktop.sh` to `/opt/lokiguard/start-desktop.sh` on the host. No code changes needed — it already works standalone.

### 4. Update `config/openbox/menu.xml`

Extend the menu to include system tools available on the host:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<openbox_menu xmlns="http://openbox.org/3.4/menu">
<menu id="root-menu" label="LokiGuard">
  <item label="🌐 Chromium Browser">
    <action name="Execute">
      <command>chromium-browser --no-sandbox --start-maximized http://captive.apple.com</command>
    </action>
  </item>
  <separator />
  <item label="📟 Terminal">
    <action name="Execute">
      <command>xterm -fa "Noto Sans Mono" -fs 12</command>
    </action>
  </item>
  <separator />
  <menu id="system-menu" label="⚙️ System">
    <item label="WiFi Networks (nmcli)">
      <action name="Execute">
        <command>xterm -fa "Noto Sans Mono" -fs 12 -e "nmcli device wifi list; bash"</command>
      </action>
    </item>
    <item label="Docker Logs">
      <action name="Execute">
        <command>xterm -fa "Noto Sans Mono" -fs 12 -e "docker logs -f lokiguard-router"</command>
      </action>
    </item>
    <item label="System Info">
      <action name="Execute">
        <command>xterm -fa "Noto Sans Mono" -fs 12 -e "htop"</command>
      </action>
    </item>
  </menu>
  <separator />
  <item label="🔄 Restart Desktop">
    <action name="Restart" />
  </item>
</menu>
</openbox_menu>
```

### 5. Remove VNC from Docker Container

Remove from `Dockerfile`:
```diff
-    xvfb \
-    x11vnc \
-    openbox \
-    chromium \
-    xterm \
-    font-noto \
-    py3-pip \
```

Remove websockify/noVNC install from `Dockerfile`.

Remove from `scripts/start-desktop.sh` (stays on host only).

Remove desktop monitoring from `scripts/entrypoint.sh`:
```diff
-    if ! pgrep x11vnc > /dev/null; then
-        echo "WARNING: x11vnc died, restarting desktop..."
-        bash "${SCRIPTS_DIR}/start-desktop.sh" &
-    fi
```

Remove the noVNC port (6080) from kill-switch INPUT rules (host manages its own firewall).

### 6. Update `config/openbox/autostart`

Same as current — auto-launches Chromium on `captive.apple.com`:
```bash
#!/bin/bash
sleep 2
chromium-browser \
  --no-sandbox \
  --start-maximized \
  "http://captive.apple.com" &
```

## Checklist

- [ ] Add VNC dependencies to `scripts/setup_pi.sh`
- [ ] Create `scripts/lokiguard-desktop.service` (systemd unit)
- [ ] Copy `start-desktop.sh` to host at `/opt/lokiguard/`
- [ ] Update `config/openbox/menu.xml` with system tools
- [ ] Remove VNC packages from `Dockerfile`
- [ ] Remove `start-desktop.sh` call and x11vnc monitor from `entrypoint.sh`
- [ ] Remove noVNC/websockify install from `Dockerfile`
- [ ] Test: flash SD card → run `setup_pi.sh` → verify VNC at `:6080`
- [ ] Test: captive portal login via Chromium on host
- [ ] Test: `nmcli` and `docker` commands via xterm in VNC

## Files to Modify

| File | Action |
|------|--------|
| `scripts/setup_pi.sh` | Add VNC package install + systemd service |
| `scripts/lokiguard-desktop.service` | **[NEW]** systemd unit |
| `mobile-router/scripts/start-desktop.sh` | Move to host `/opt/lokiguard/` |
| `mobile-router/config/openbox/menu.xml` | Add system tools submenu |
| `mobile-router/Dockerfile` | Remove all VNC/desktop packages |
| `mobile-router/scripts/entrypoint.sh` | Remove desktop start + monitor |
| `mobile-router/scripts/kill-switch.sh` | Remove port 6080 INPUT rule |

## Dependencies

- Issue #009 (Captive Portal Handling)
- Raspberry Pi Imager + SSH key setup

## Priority
High — emergency system access and captive portal authentication

## Labels
`enhancement`, `desktop`, `infrastructure`, `phase-2`
