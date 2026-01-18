# Enhanced Status Dashboard

## Description
Improve the dashboard with better status display and basic real-time updates.

## Acceptance Criteria
- [ ] Show detailed connection status
- [ ] Display exit node information
- [ ] List connected devices
- [ ] Auto-refresh status every 5 seconds
- [ ] Mobile-friendly responsive design

## Features

### Status Display
- VPN mode: Fast / Stealth
- Connection status: Connected / Connecting / Disconnected (color-coded)
- Active exit node name and location
- Connection uptime
- Public IP address (fetched from exit node)

### Connected Devices
- Read from dnsmasq leases file
- Show: hostname (if available), IP address, MAC address
- Count of connected devices

### System Info (Optional Section)
- CPU temperature
- Memory usage
- Uptime

## Implementation

### Auto-Refresh (Simple JavaScript)
```javascript
// Refresh status every 5 seconds
setInterval(function() {
  fetch('/api/status')
    .then(response => response.json())
    .then(data => updateDashboard(data));
}, 5000);
```

### Status Endpoint Enhancement
```json
{
  "vpn_mode": "fast",
  "connected": true,
  "exit_node": {
    "name": "home-node",
    "location": "US"
  },
  "uptime_seconds": 3600,
  "public_ip": "1.2.3.4",
  "devices": [
    {"hostname": "iPhone", "ip": "192.168.4.10", "mac": "aa:bb:cc:dd:ee:ff"}
  ],
  "device_count": 3
}
```

## Files to Create/Update
- Update `mobile-router/web-dashboard/views/index.erb`
- Update `mobile-router/web-dashboard/public/style.css`
- Update `mobile-router/web-dashboard/public/app.js`

## Future Enhancements (Not v1)
- WebSocket for instant updates
- Connection quality graphs
- Historical data
- Per-device bandwidth usage

## Dependencies
- Issue #005 (Mobile Router Web Dashboard)
- Issue #010 (Auto-Failover and Health Check System)

## Priority
Medium

## Labels
`enhancement`, `web`, `ui`, `dashboard`, `phase-3`
