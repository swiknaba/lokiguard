# Emergency Panic Endpoint Implementation

## Description
Implement an emergency "panic" feature that instantly disables WiFi broadcasting and VPN connections, clearing sensitive data from memory. This provides a quick response mechanism for high-risk situations.

## Acceptance Criteria
- [ ] Create panic endpoint in web dashboard API
- [ ] Implement physical button trigger (GPIO) for hardware panic
- [ ] Disable WiFi broadcast (hostapd) instantly
- [ ] Disconnect all VPN tunnels immediately
- [ ] Clear WireGuard/V2Ray keys from memory (not from disk)
- [ ] Flash LED indicator to confirm panic mode
- [ ] Require manual intervention to restore normal operation
- [ ] Document panic and recovery procedures

## Technical Requirements

### Panic Triggers
1. **Web Dashboard Button**: Large red button on dashboard (confirmation required)
2. **API Endpoint**: `POST /api/panic` with authentication
3. **Physical Button**: GPIO button on Raspberry Pi (optional)
4. **Keyboard Shortcut**: If OLED/keyboard attached (future)

### Panic Sequence
```bash
#!/bin/bash
# panic.sh - Emergency shutdown sequence

# 1. Stop WiFi broadcast immediately
killall hostapd

# 2. Disconnect VPN tunnels
wg-quick down wg-fast 2>/dev/null
killall v2ray 2>/dev/null

# 3. Clear in-memory keys (not persistent storage)
# WireGuard keys are in kernel, interface removal clears them
ip link delete wg-fast 2>/dev/null

# 4. Drop all network connections
iptables -F
iptables -P INPUT DROP
iptables -P OUTPUT DROP
iptables -P FORWARD DROP

# 5. Signal panic mode
echo "PANIC" > /tmp/lokiguard-panic-mode

# 6. Flash LED (error LED rapid blink)
# Handled by LED service

echo "Panic mode activated at $(date)"
```

### Ruby Service Implementation
```ruby
# typed: strict
# frozen_string_literal: true

class PanicService
  extend T::Sig

  sig { params(confirm: T::Boolean).returns(Kirei::Services::Result) }
  def self.call(confirm:)
    return Kirei::Services::Result.failure(error: "Confirmation required") unless confirm

    # Log panic activation
    LoggingService.security(
      message: "PANIC MODE ACTIVATED",
      context: { timestamp: Time.now.iso8601 }
    )

    # Execute panic sequence
    execute_panic_sequence

    # Update status
    update_panic_status

    # Notify (if external alerting configured)
    send_panic_notification

    Kirei::Services::Result.success(data: { status: "panic_active" })
  end

  private

  sig { void }
  def self.execute_panic_sequence
    system("/opt/lokiguard/scripts/panic.sh")
  end
end
```

### Recovery Procedure
Recovery from panic mode requires:
1. Physical access to device
2. SSH connection (if bastion accessible) or direct console
3. Manual restart of services: `docker-compose restart`
4. Optional: Review logs before resuming normal operation

### Dashboard UI
- Large red "PANIC" button on main status page
- Confirmation modal: "This will immediately disconnect all devices. Are you sure?"
- Panic mode indicator: Full-screen red overlay showing "PANIC MODE ACTIVE"
- Recovery instructions displayed on panic screen

## Security Considerations
- Panic endpoint requires authentication (same as dashboard)
- Log all panic activations with timestamp
- Optional: Notify external service (email/Telegram) when panic triggered
- Consider rate limiting to prevent accidental multiple triggers
- Physical button should have debounce protection

## Files to Create
- `mobile-router/scripts/panic.sh`
- `mobile-router/scripts/recovery.sh`
- `mobile-router/web-dashboard/services/panic_service.rb`
- `mobile-router/web-dashboard/services/recovery_service.rb`
- `mobile-router/web-dashboard/views/panic.erb`
- `mobile-router/web-dashboard/public/panic.js`
- `docs/panic-recovery.md`

## Dependencies
- Issue #003 (Mobile Router Docker Compose Setup)
- Issue #005 (Mobile Router Web Dashboard)
- Issue #012 (Security Hardening)

## Priority
Low (Nice-to-have for v1.0, important for enterprise/journalist edition)

## Labels
`security`, `emergency`, `phase-4`, `optional`
