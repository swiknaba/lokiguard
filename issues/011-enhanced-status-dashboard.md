# Enhanced Status Dashboard with Real-Time Updates

## Description
Enhance the web dashboard with real-time status updates, detailed connection information, and improved user interface for monitoring VPN connections and system health.

## Acceptance Criteria
- [ ] Add real-time WebSocket connection for live updates
- [ ] Display comprehensive connection status information
- [ ] Show exit node details and connection metrics
- [ ] Add interactive connection quality graphs
- [ ] Implement device management interface
- [ ] Create system information display
- [ ] Add connection history and logging viewer
- [ ] Support mobile-responsive design

## Features

### Real-Time Status Display
- Current VPN mode (Fast/Stealth/Auto)
- Active exit node information
- Connection status (Connected/Connecting/Disconnected)
- Public IP address and location
- Connection uptime and stability
- Real-time speed and latency metrics

### Connection Details
- Exit node list with status indicators
- Connection quality scores
- Latency graphs (last 24 hours)
- Speed test results
- Failover event history
- DNS leak test results

### Device Management
- Connected devices list with names/IPs
- Per-device data usage statistics
- Device connection history
- Ability to block/unblock devices
- Device-specific routing rules (future)

### System Information
- Raspberry Pi system stats (CPU, memory, temperature)
- WiFi interface status
- Upstream connection information
- Container status and resource usage
- Storage usage and available space

## Technical Implementation

### WebSocket Integration
```ruby
# typed: strict
# frozen_string_literal: true

class StatusWebSocket
  extend T::Sig

  sig { params(ws: T.untyped).void }
  def self.handle_connection(ws)
    # Send initial status
    # Start periodic updates
    # Handle client messages
  end

  private

  sig { returns(T::Hash[String, T.untyped]) }
  def self.get_current_status
    {
      vpn_mode: get_vpn_mode,
      connection_status: get_connection_status,
      exit_node: get_active_exit_node,
      public_ip: get_public_ip,
      connected_devices: get_connected_devices,
      system_stats: get_system_stats
    }
  end
end
```

### Real-Time Metrics Collection
```ruby
# typed: strict
# frozen_string_literal: true

class MetricsCollectionService
  extend T::Sig

  sig { returns(Kirei::Services::Result) }
  def self.call
    # Collect real-time metrics
    # Update WebSocket clients
    # Store historical data
  end

  private

  sig { returns(T::Hash[String, T.untyped]) }
  def self.collect_network_metrics
    # Speed, latency, packet loss
  end

  sig { returns(T::Hash[String, T.untyped]) }
  def self.collect_system_metrics
    # CPU, memory, temperature
  end
end
```

### Frontend JavaScript
```javascript
// Real-time dashboard updates
class DashboardUpdater {
  constructor() {
    this.websocket = null;
    this.reconnectInterval = 5000;
    this.charts = {};
  }

  connect() {
    this.websocket = new WebSocket('ws://192.168.4.1:8080/ws');
    this.websocket.onmessage = (event) => {
      const data = JSON.parse(event.data);
      this.updateDashboard(data);
    };
  }

  updateDashboard(data) {
    // Update status indicators
    // Refresh connection info
    // Update charts and graphs
  }
}
```

## Dashboard Pages

### Main Status Page (`/`)
- Connection status overview
- Quick mode switching
- Key metrics display
- Alert notifications

### Detailed Status Page (`/status`)
- Comprehensive connection information
- Real-time metrics graphs
- Exit node comparison table
- Historical performance data

### Devices Page (`/devices`)
- Connected devices list
- Per-device statistics
- Device management controls
- Connection history

### System Page (`/system`)
- Raspberry Pi system information
- Container status
- Network interface details
- Log viewer and diagnostics

## UI Enhancements

### Status Indicators
- Color-coded connection status (green/yellow/red)
- Signal strength indicators
- Connection quality meters
- Animated loading states

### Interactive Charts
- Real-time latency graphs
- Speed test history
- Connection uptime visualization
- Device usage charts

### Mobile Responsive Design
- Optimized for phone/tablet viewing
- Touch-friendly interface
- Simplified mobile navigation
- Responsive grid layouts

## Files to Create
- `mobile-router/web-dashboard/websocket.rb`
- `mobile-router/web-dashboard/services/metrics_collection_service.rb`
- `mobile-router/web-dashboard/services/device_management_service.rb`
- `mobile-router/web-dashboard/services/system_info_service.rb`
- `mobile-router/web-dashboard/views/status_detailed.erb`
- `mobile-router/web-dashboard/views/system_info.erb`
- `mobile-router/web-dashboard/public/dashboard.js`
- `mobile-router/web-dashboard/public/charts.js`
- `mobile-router/web-dashboard/public/mobile.css`

## Dependencies
- Issue #005 (Mobile Router Web Dashboard)
- Issue #010 (Auto-Failover and Health Check System)

## Priority
Medium

## Labels
`enhancement`, `web`, `ui`, `real-time`, `dashboard`, `phase-3`
