# Auto-Failover and Health Check System

## Description
Implement comprehensive health monitoring and automatic failover system to ensure reliable VPN connections by switching between exit nodes and VPN modes when connections degrade or fail.

## Acceptance Criteria
- [ ] Create continuous health monitoring for all VPN connections
- [ ] Implement automatic failover between exit nodes
- [ ] Support failover between VPN modes (Fast ↔ Stealth)
- [ ] Add latency and speed testing for connection quality
- [ ] Create connection scoring algorithm
- [ ] Implement intelligent exit node selection
- [ ] Add health check logging and metrics
- [ ] Support manual override of automatic failover

## Technical Requirements

### Health Check Types
1. **Basic Connectivity**: Ping test through VPN tunnel
2. **DNS Resolution**: Test DNS queries through tunnel
3. **HTTP Connectivity**: Test HTTP requests to known endpoints
4. **Speed Test**: Measure download/upload speeds
5. **Latency Test**: Measure round-trip time
6. **Packet Loss**: Monitor connection stability

### Failover Logic
- Primary → Secondary exit node (same VPN mode)
- Fast mode → Stealth mode (if all Fast nodes fail)
- Stealth mode → Fast mode (if all Stealth nodes fail)
- Complete disconnection with kill switch activation

### Connection Scoring
```ruby
# Connection quality score (0-100)
score = base_score
score -= (latency_ms / 10)        # Latency penalty
score -= (packet_loss_percent * 2) # Packet loss penalty
score += (speed_mbps / 10)        # Speed bonus
score = [0, [100, score].min].max # Clamp to 0-100
```

## Implementation Details

### Health Monitor Service
```ruby
# typed: strict
# frozen_string_literal: true

class HealthMonitorService
  extend T::Sig

  sig { params(connection_id: String).returns(Kirei::Services::Result) }
  def self.call(connection_id:)
    # Run comprehensive health checks
    # Return connection status and metrics
  end

  private

  sig { params(endpoint: String).returns(T::Boolean) }
  def self.test_connectivity(endpoint)
    # Ping test implementation
  end

  sig { params(dns_server: String).returns(T::Boolean) }
  def self.test_dns(dns_server)
    # DNS resolution test
  end

  sig { returns(Float) }
  def self.measure_speed
    # Speed test implementation
  end
end
```

### Failover Service
```ruby
# typed: strict
# frozen_string_literal: true

class FailoverService
  extend T::Sig

  sig { params(current_node: String, reason: String).returns(Kirei::Services::Result) }
  def self.call(current_node:, reason:)
    # Find best alternative connection
    # Switch to new connection
    # Update routing rules
    # Log failover event
  end
end
```

### Health Check Configuration
```yaml
health_checks:
  interval: 30                    # Check every 30 seconds
  timeout: 10                     # 10 second timeout per test
  failure_threshold: 3            # 3 consecutive failures trigger failover
  recovery_threshold: 2           # 2 consecutive successes mark recovery

tests:
  ping:
    enabled: true
    targets: ["8.8.8.8", "1.1.1.1"]
    max_latency: 500              # ms

  dns:
    enabled: true
    servers: ["8.8.8.8", "1.1.1.1"]
    test_domains: ["google.com", "cloudflare.com"]

  http:
    enabled: true
    urls: ["http://httpbin.org/ip", "https://ipinfo.io/ip"]
    max_response_time: 5000       # ms

  speed:
    enabled: false                # Disabled by default (bandwidth intensive)
    test_size: "1MB"
    min_speed: 1.0                # Mbps
```

### Monitoring Dashboard Integration
- Real-time connection status display
- Health metrics visualization
- Failover event log
- Manual failover controls
- Connection quality graphs

## Background Process
```ruby
# Health monitoring daemon
class HealthMonitorDaemon
  def start
    loop do
      check_all_connections
      handle_failovers
      update_dashboard
      sleep(30) # Check every 30 seconds
    end
  end

  private

  def check_all_connections
    # Test all configured exit nodes
    # Update connection scores
    # Mark failed connections
  end

  def handle_failovers
    # Check if current connection failed
    # Select best alternative
    # Perform failover if needed
  end
end
```

## Files to Create
- `mobile-router/web-dashboard/services/health_monitor_service.rb`
- `mobile-router/web-dashboard/services/failover_service.rb`
- `mobile-router/web-dashboard/services/connection_scoring_service.rb`
- `mobile-router/scripts/health-check-daemon.rb`
- `mobile-router/config/health-checks.yml`
- `mobile-router/web-dashboard/views/health_status.erb`
- `mobile-router/web-dashboard/public/health-monitor.js`

## Dependencies
- Issue #006 (WireGuard Client/Server Configuration)
- Issue #007 (V2Ray/VMess Stealth VPN Setup)
- Issue #008 (Traffic Routing System)

## Priority
High

## Labels
`enhancement`, `reliability`, `monitoring`, `failover`, `phase-3`
