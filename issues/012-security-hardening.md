# Security Hardening and Kill Switch Implementation

## Description
Implement comprehensive security measures including DNS leak prevention, kill switch functionality, and system-wide security hardening for both exit nodes and mobile router.

## Acceptance Criteria
- [ ] Implement DNS leak prevention
- [ ] Create robust kill switch functionality
- [ ] Harden SSH access on all systems
- [ ] Implement firewall rules for exit nodes
- [ ] Add intrusion detection and monitoring
- [ ] Secure API endpoints with authentication
- [ ] Implement secure key storage
- [ ] Add security audit logging

## Security Measures

### Kill Switch Implementation
- Block all traffic when VPN is disconnected
- Whitelist local network communication
- Allow emergency SSH access
- Graceful recovery when VPN reconnects
- Support for maintenance mode

### DNS Leak Prevention
- Force all DNS queries through VPN tunnel
- Block direct DNS requests to upstream servers
- Implement DNS-over-HTTPS (DoH) as backup
- Monitor and alert on DNS leaks
- Support custom DNS servers

### Firewall Hardening
- Restrict exit node access to essential ports only
- Implement rate limiting for API endpoints
- Block unnecessary outbound connections
- Add geographic IP blocking (optional)
- Create custom iptables rules

## Implementation Details

### Kill Switch iptables Rules
```bash
#!/bin/bash
# Kill switch implementation

# Flush existing rules
iptables -F
iptables -X

# Default policies (drop everything)
iptables -P INPUT DROP
iptables -P FORWARD DROP
iptables -P OUTPUT DROP

# Allow loopback
iptables -A INPUT -i lo -j ACCEPT
iptables -A OUTPUT -o lo -j ACCEPT

# Allow local network (192.168.4.0/24)
iptables -A INPUT -s 192.168.4.0/24 -j ACCEPT
iptables -A OUTPUT -d 192.168.4.0/24 -j ACCEPT

# Allow established connections
iptables -A INPUT -m state --state ESTABLISHED,RELATED -j ACCEPT
iptables -A OUTPUT -m state --state ESTABLISHED,RELATED -j ACCEPT

# Allow VPN traffic only
iptables -A OUTPUT -o wg-fast -j ACCEPT
iptables -A OUTPUT -o v2ray-stealth -j ACCEPT

# Allow emergency SSH (from local network only)
iptables -A INPUT -p tcp --dport 22 -s 192.168.4.0/24 -j ACCEPT

# Block everything else (kill switch active)
iptables -A OUTPUT -j LOG --log-prefix "KILL-SWITCH: "
iptables -A OUTPUT -j DROP
```

### DNS Leak Prevention
```bash
#!/bin/bash
# DNS leak prevention

# Redirect all DNS queries to VPN DNS
iptables -t nat -A OUTPUT -p udp --dport 53 -j DNAT --to 10.66.66.1:53
iptables -t nat -A OUTPUT -p tcp --dport 53 -j DNAT --to 10.66.66.1:53

# Block direct DNS queries
iptables -A OUTPUT -p udp --dport 53 -d 8.8.8.8 -j DROP
iptables -A OUTPUT -p tcp --dport 53 -d 8.8.8.8 -j DROP

# Allow DNS only through VPN
iptables -A OUTPUT -p udp --dport 53 -o wg-fast -j ACCEPT
iptables -A OUTPUT -p tcp --dport 53 -o wg-fast -j ACCEPT
```

### Ruby Security Services
```ruby
# typed: strict
# frozen_string_literal: true

class KillSwitchService
  extend T::Sig

  sig { params(enabled: T::Boolean).returns(Kirei::Services::Result) }
  def self.call(enabled:)
    if enabled
      enable_kill_switch
    else
      disable_kill_switch
    end
  end

  private

  sig { void }
  def self.enable_kill_switch
    # Apply restrictive iptables rules
    # Block all non-VPN traffic
    # Log kill switch activation
  end

  sig { void }
  def self.disable_kill_switch
    # Remove restrictive rules
    # Allow normal traffic flow
    # Log kill switch deactivation
  end
end
```

```ruby
# typed: strict
# frozen_string_literal: true

class DnsLeakPreventionService
  extend T::Sig

  sig { returns(Kirei::Services::Result) }
  def self.call
    # Test for DNS leaks
    # Configure DNS redirection
    # Monitor DNS queries
  end

  private

  sig { returns(T::Boolean) }
  def self.dns_leak_detected?
    # Check if DNS queries bypass VPN
  end
end
```

### SSH Hardening
```bash
# /etc/ssh/sshd_config hardening
Port 2222                          # Non-default port
Protocol 2                         # SSH version 2 only
PermitRootLogin no                 # Disable root login
PasswordAuthentication no          # Key-based auth only
PubkeyAuthentication yes           # Enable public key auth
AuthorizedKeysFile .ssh/authorized_keys
PermitEmptyPasswords no           # No empty passwords
X11Forwarding no                  # Disable X11 forwarding
ClientAliveInterval 300           # Keep alive timeout
ClientAliveCountMax 2             # Max keep alive attempts
MaxAuthTries 3                    # Max authentication attempts
LoginGraceTime 30                 # Login timeout
```

### Exit Node Firewall
```bash
#!/bin/bash
# Exit node firewall rules

# Allow WireGuard
iptables -A INPUT -p udp --dport 51820 -j ACCEPT

# Allow V2Ray
iptables -A INPUT -p tcp --dport 443 -j ACCEPT
iptables -A INPUT -p udp --dport 8443 -j ACCEPT

# Allow SSH (custom port)
iptables -A INPUT -p tcp --dport 2222 -j ACCEPT

# Allow API endpoints
iptables -A INPUT -p tcp --dport 8080 -j ACCEPT

# Drop everything else
iptables -P INPUT DROP
iptables -P FORWARD DROP
```

### Security Monitoring
```ruby
# typed: strict
# frozen_string_literal: true

class SecurityMonitoringService
  extend T::Sig

  sig { returns(Kirei::Services::Result) }
  def self.call
    # Monitor failed login attempts
    # Check for unusual network activity
    # Verify VPN tunnel integrity
    # Alert on security events
  end

  private

  sig { returns(T::Array[String]) }
  def self.check_failed_logins
    # Parse auth logs for failed attempts
  end

  sig { returns(T::Boolean) }
  def self.verify_tunnel_integrity
    # Check encryption and authentication
  end
end
```

## Files to Create
- `mobile-router/scripts/kill-switch.sh`
- `mobile-router/scripts/dns-leak-prevention.sh`
- `mobile-router/scripts/security-hardening.sh`
- `exit-node/scripts/firewall-setup.sh`
- `exit-node/scripts/ssh-hardening.sh`
- `mobile-router/web-dashboard/services/kill_switch_service.rb`
- `mobile-router/web-dashboard/services/dns_leak_prevention_service.rb`
- `mobile-router/web-dashboard/services/security_monitoring_service.rb`
- `docs/security-guide.md`

## Dependencies
- Issue #003 (Mobile Router Docker Compose Setup)
- Issue #008 (Traffic Routing System)

## Priority
High

## Labels
`security`, `hardening`, `kill-switch`, `dns`, `phase-3`
