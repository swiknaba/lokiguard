# Mobile Router Backend

Ruby API for LokiGuard mobile router using the Kirei framework.

## Endpoints

- `GET /healthz` - Health check (returns 204)
- `GET /api/status` - Current VPN and connection status
- `POST /api/mode` - Switch VPN mode (fast/stealth)
- `POST /api/reconnect` - Trigger VPN reconnect

## Setup

```bash
# Scaffold the app (run once)
bundle exec kirei new "MobileRouterApi"

# Install dependencies
bundle install

# Run locally
bundle exec puma -C config/puma.rb
```

## Docker

The backend is included in the main mobile-router Docker image.
