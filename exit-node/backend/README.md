# Exit Node Backend

Ruby API for LokiGuard exit nodes using the Kirei framework.

## Endpoints

- `GET /api/healthz` - Health check (returns 204)
- `GET /api/livez` - Liveness probe
- `GET /api/public-key` - WireGuard public key and endpoint
- `GET /api/node-info` - Node metadata (name, location, protocols)
- `POST /api/register-peer` - Look up the assigned address of a registered WireGuard peer
- `GET /api/subscribe` - VMess subscription link for V2Ray clients

## Development

```bash
# Scaffold the app (run once)
bundle exec kirei new "ExitNodeApi"

# Install dependencies
bundle install

# Run locally
bundle exec puma -C config/puma.rb

# Run with reloading
bundle exec puma -C config/puma.rb -e development
```

## Docker

```bash
docker build -t lokiguard-api .
docker run -p 8080:8080 lokiguard-api
```
