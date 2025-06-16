# Mobile Router Web Dashboard

## Description
Create a Ruby web dashboard for the mobile router using Kirei framework with mode selection, status display, and basic configuration features.

## Acceptance Criteria
- [ ] Create Ruby web application using Kirei framework
- [ ] Implement mode selection UI (Fast/Stealth toggle)
- [ ] Display current tunnel status and connection info
- [ ] Show connected devices list
- [ ] Add manual reconnect functionality
- [ ] Implement basic authentication (hardcoded password)
- [ ] Create responsive HTML/CSS interface
- [ ] Add real-time status updates (JavaScript)
- [ ] Bind to 192.168.4.1:8080 only

## Features

### Dashboard Pages
1. **Status Page** (`/`)
   - Current VPN mode (Fast/Stealth)
   - Tunnel status (Connected/Disconnected)
   - Exit node information
   - Connected devices count
   - Public IP address

2. **Configuration Page** (`/config`)
   - VPN mode toggle
   - Exit node selection dropdown
   - Manual reconnect button
   - WiFi upstream configuration

3. **Devices Page** (`/devices`)
   - List of connected devices
   - Device names and IP addresses
   - Data usage per device (future)

### API Endpoints
- `GET /api/status` - Current status JSON
- `POST /api/mode` - Switch VPN mode
- `POST /api/reconnect` - Manual reconnect
- `GET /api/devices` - Connected devices list

## Technical Requirements
- Ruby 3+ with Kirei framework
- Sorbet type checking (`# typed: strict`)
- All strings double-quoted
- Service objects with `.call` class methods
- Plain HTML/CSS/JavaScript (no frameworks)
- Responsive design with TailwindCSS
- Basic HTTP authentication
- CSRF protection

## Files to Create
- `mobile-router/web-dashboard/Gemfile`
- `mobile-router/web-dashboard/app.rb` (Sinatra app)
- `mobile-router/web-dashboard/config.ru`
- `mobile-router/web-dashboard/views/layout.erb`
- `mobile-router/web-dashboard/views/index.erb` (status page)
- `mobile-router/web-dashboard/views/config.erb`
- `mobile-router/web-dashboard/views/devices.erb`
- `mobile-router/web-dashboard/public/style.css`
- `mobile-router/web-dashboard/public/app.js`
- `mobile-router/web-dashboard/services/` (various service objects)

## Dependencies
- Issue #003 (Mobile Router Docker Compose Setup)

## Priority
High

## Labels
`enhancement`, `ruby`, `web`, `ui`, `phase-1`
