# Exit Node Backend

Ruby API for LokiGuard exit nodes using the Kirei framework.

## Endpoints

- `GET /healthz` - Health check (returns 204)
- `GET /public-key` - WireGuard public key and endpoint
- `GET /node-info` - Node metadata (name, location, protocols)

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
