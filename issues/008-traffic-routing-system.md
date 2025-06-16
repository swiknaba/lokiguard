# Traffic Routing System

## Description
Implement intelligent traffic routing system on the mobile router that can switch between Fast (WireGuard) and Stealth (V2Ray) modes based on user selection and automatically handle failover scenarios.

## Acceptance Criteria
- [ ] Create routing logic for Fast vs Stealth mode selection
- [ ] Implement iptables rules for traffic steering
- [ ] Add automatic failover between VPN modes
- [ ] Support multiple exit nodes per mode
- [ ] Create traffic analysis and health monitoring
- [ ] Implement kill switch functionality
- [ ] Add DNS routing and leak prevention
- [ ] Support per-device routing rules (future)

## Technical Requirements

### Routing Modes
1. **Fast Mode**: Route all traffic through WireGuard tunnel
2. **Stealth Mode**: Route all traffic through V2Ray tunnel
3. **Auto Mode**: Automatically select based on connection health
4. **Kill Switch**: Block all traffic if no VPN is available

### Traffic Flow Management
- Create separate routing tables for each VPN mode
- Use iptables MARK to tag packets for routing
- Implement policy-based routing with `ip rule`
- Handle DNS requests through VPN tunnels
- Prevent DNS leaks with forced DNS routing

### Health Monitoring
- Continuous health checks for all VPN connections
- Latency and speed testing for exit nodes
- Automatic failover based on performance metrics
- Connection quality scoring system
- Historical connection data logging

## Implementation Details

### Routing Tables
```bash
# Create custom routing tables
echo "100 fast" >> /etc/iproute2/rt_tables
echo "200 stealth" >> /etc/iproute2/rt_tables

# Fast mode routing (WireGuard)
ip route add default dev wg-fast table fast
ip rule add fwmark 0x1 lookup fast

# Stealth mode routing (V2Ray)
ip route add default dev v2ray-stealth table stealth
ip rule add fwmark 0x2 lookup stealth
```

### iptables Rules
```bash
# Mark packets for fast mode
iptables -t mangle -A OUTPUT -j MARK --set-mark 0x1

# Mark packets for stealth mode
iptables -t mangle -A OUTPUT -j MARK --set-mark 0x2

# Kill switch - drop unmarked packets
iptables -A OUTPUT ! -o lo -m mark --mark 0x0 -j DROP
```

### DNS Configuration
```bash
# Force DNS through VPN
iptables -t nat -A OUTPUT -p udp --dport 53 -j DNAT --to 10.66.66.1:53
iptables -t nat -A OUTPUT -p tcp --dport 53 -j DNAT --to 10.66.66.1:53
```

## Ruby Service Objects

### Traffic Routing Service
```ruby
# typed: strict
# frozen_string_literal: true

class TrafficRoutingService
  extend T::Sig

  sig { params(mode: String).returns(Kirei::Services::Result) }
  def self.call(mode:)
    # Implementation for switching routing modes
  end
end
```

### Health Monitoring Service
```ruby
# typed: strict
# frozen_string_literal: true

class HealthMonitoringService
  extend T::Sig

  sig { returns(Kirei::Services::Result) }
  def self.call
    # Implementation for health monitoring
  end
end
```

## Files to Create
- `mobile-router/scripts/routing-setup.sh`
- `mobile-router/scripts/traffic-rules.sh`
- `mobile-router/scripts/health-monitor.sh`
- `mobile-router/web-dashboard/services/traffic_routing_service.rb`
- `mobile-router/web-dashboard/services/health_monitoring_service.rb`
- `mobile-router/web-dashboard/services/kill_switch_service.rb`
- `mobile-router/config/routing/iptables-rules.sh`
- `mobile-router/config/routing/policy-routes.conf`

## Dependencies
- Issue #003 (Mobile Router Docker Compose Setup)
- Issue #006 (WireGuard Client/Server Configuration)
- Issue #007 (V2Ray/VMess Stealth VPN Setup)

## Priority
High

## Labels
`enhancement`, `networking`, `routing`, `iptables`, `phase-2`
