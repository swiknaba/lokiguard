# Mobile Router Web Dashboard

## Description
Create a web dashboard for the mobile router using Kirei framework with Sorbet type checking for mode selection, status display, and basic configuration.

## Acceptance Criteria
- [x] Create Ruby web application using Kirei framework
- [x] Sorbet type checking (`# typed: strict`)
- [x] Single-page dashboard showing status and mode selection
- [x] Display current tunnel status (Connected/Disconnected)
- [x] Fast/Stealth mode toggle
- [x] Manual reconnect button
- [ ] Simple password protection (environment variable)
- [x] Use Kirei's built-in logging
- [ ] Bind to 192.168.4.1:8080 only

## Features

### Single Dashboard Page (`/`)
- Current VPN mode (Fast/Stealth)
- Connection status indicator (green/yellow/red)
- Active exit node name
- Mode switch buttons
- Reconnect button
- Connected devices count (from dnsmasq leases)

### API Endpoints
- `GET /api/status` - Current status JSON
- `POST /api/mode` - Switch VPN mode (fast/stealth)
- `POST /api/reconnect` - Trigger reconnect

## Technical Requirements
- Ruby 3+ with Kirei framework
- Sorbet type checking (`# typed: strict`)
- All strings double-quoted
- Service objects with `.call` class methods
- Return `Kirei::Services::Result` objects
- Plain CSS or TailwindCSS
- Vanilla JS (no heavy frameworks)
- Basic HTTP auth with env password
- JavaScript for status polling (every 5 seconds)

## Example Service
```ruby
# typed: strict
# frozen_string_literal: true

class SwitchModeService
  extend T::Sig

  sig { params(mode: String).returns(Kirei::Services::Result) }
  def self.call(mode:)
    return Kirei::Services::Result.failure(error: "Invalid mode") unless %w[fast stealth].include?(mode)

    result = system("/opt/lokiguard/scripts/switch-mode.sh", mode)

    if result
      Kirei::Logging.logger.info("Mode switched to #{mode}")
      Kirei::Services::Result.success(data: { mode: mode })
    else
      Kirei::Services::Result.failure(error: "Failed to switch mode")
    end
  end
end
```

## Files to Create
- `mobile-router/web-dashboard/Gemfile`
- `mobile-router/web-dashboard/app.rb`
- `mobile-router/web-dashboard/config.ru`
- `mobile-router/web-dashboard/views/index.erb`
- `mobile-router/web-dashboard/public/style.css`
- `mobile-router/web-dashboard/public/app.js`
- `mobile-router/web-dashboard/services/switch_mode_service.rb`
- `mobile-router/web-dashboard/services/status_service.rb`

## Dependencies
- Issue #003 (Mobile Router Docker Compose Setup)

## Priority
High

## Labels
`enhancement`, `ruby`, `web`, `ui`, `phase-1`
