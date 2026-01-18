# Logging and Monitoring System

## Description
Implement logging and monitoring using Kirei's built-in capabilities for debugging and operational visibility.

## Acceptance Criteria
- [ ] Use Kirei's built-in logging throughout all Ruby services
- [ ] Configure file-based log output
- [ ] Log important events (mode changes, failovers, errors)
- [ ] Use Kirei's metrics for performance tracking
- [ ] Simple log viewer in dashboard (optional)

## Technical Requirements

### Kirei Logging
Kirei framework includes built-in logging. Configure it to write to local files:

```ruby
# typed: strict
# frozen_string_literal: true

# In app initialization
Kirei.configure do |config|
  config.log_level = :info
  config.log_output = File.open("/var/log/lokiguard/app.log", "a")
end
```

### What to Log
- Startup and shutdown
- Mode switches (Fast ↔ Stealth)
- Connection events (connected, disconnected)
- Failover events
- API requests and responses
- Errors and warnings
- Health check results

### Using Kirei Logger
```ruby
# typed: strict
# frozen_string_literal: true

class SwitchModeService
  extend T::Sig

  sig { params(mode: String).returns(Kirei::Services::Result) }
  def self.call(mode:)
    Kirei::Logging.logger.info("Switching to #{mode} mode")

    result = execute_switch(mode)

    if result
      Kirei::Logging.logger.info("Successfully switched to #{mode} mode")
      Kirei::Services::Result.success(data: { mode: mode })
    else
      Kirei::Logging.logger.error("Failed to switch to #{mode} mode")
      Kirei::Services::Result.failure(error: "Mode switch failed")
    end
  end
end
```

### Kirei Metrics
Use Kirei's built-in metrics for tracking:

```ruby
# Track API response times
Kirei::Metrics.measure("api.status.duration") do
  StatusService.call
end

# Track events
Kirei::Metrics.increment("vpn.mode_switch", tags: { mode: "fast" })
Kirei::Metrics.increment("vpn.failover", tags: { from: "node1", to: "node2" })
```

### Log Rotation
Configure logrotate for log files:

```
# /etc/logrotate.d/lokiguard
/var/log/lokiguard/*.log {
    daily
    rotate 7
    compress
    delaycompress
    missingok
    notifempty
}
```

### Shell Script Logging
For non-Ruby scripts, use simple logging:

```bash
#!/bin/bash
log() {
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" >> /var/log/lokiguard/system.log
}

log "INFO: Starting health check"
log "ERROR: VPN connection failed"
```

## Dashboard Log Viewer (Optional)
Simple endpoint to view recent logs:

```ruby
# typed: strict
# frozen_string_literal: true

class LogViewerService
  extend T::Sig

  sig { params(lines: Integer).returns(Kirei::Services::Result) }
  def self.call(lines: 100)
    log_content = `tail -n #{lines} /var/log/lokiguard/app.log`
    Kirei::Services::Result.success(data: { logs: log_content })
  end
end
```

## Files to Create/Update
- Configure Kirei logging in all Ruby apps
- Add `/var/log/lokiguard/` directory to Docker volumes
- `/etc/logrotate.d/lokiguard` for rotation
- Optional: `services/log_viewer_service.rb`

## Dependencies
- Issue #003 (Mobile Router Docker Compose Setup)
- Issue #005 (Mobile Router Web Dashboard)

## Priority
Medium

## Labels
`enhancement`, `logging`, `monitoring`, `phase-4`
